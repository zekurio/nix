{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents;
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;

  inherit (inputs.llm-agents.packages.${system}) pi;

  # macOS gets the T3 Code app from Homebrew, whose cask ships no `t3`, and
  # the app updates itself. A CLI of another version refuses to touch the
  # database the app's server owns (ServerOwnsDatabaseError), so `t3` runs
  # the server bundled in the app, in Electron's Node mode.
  t3AppCli = let
    app = "/Applications/T3 Code (Beta).app/Contents";
  in
    pkgs.writeShellApplication {
      name = "t3";
      text = ''
        bin=${lib.escapeShellArg "${app}/MacOS/T3 Code (Beta)"}
        entry=${lib.escapeShellArg "${app}/Resources/app.asar/apps/server/dist/bin.mjs"}
        if [ ! -x "$bin" ]; then
          echo "t3: T3 Code app not found at $bin" >&2
          exit 1
        fi
        ELECTRON_RUN_AS_NODE=1 exec "$bin" "$entry" "$@"
      '';
    };
in {
  options.agents.t3Desktop = lib.mkEnableOption "T3 Code Desktop" // {default = isDarwin;};

  options.agents.t3code = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    # providerPackages replaces llm-agents' default providers, which would
    # otherwise put every agent it packages on T3 Code's PATH. GUI launches
    # and systemd services do not inherit the interactive shell PATH, so
    # it carries the tools as well.
    default = inputs.llm-agents.packages.${system}.t3code.override {
      providerPackages =
        [
          pkgs.git
          pkgs.gh
          pkgs.openssh
          pi
        ]
        # T3 Code installs its device hub with npm and encodes an
        # emulator's screen with ffmpeg's libx264.
        ++ lib.optionals cfg.android.enable [
          pkgs.nodejs
          pkgs.ffmpeg-headless
        ];
    };
    description = "T3 Code with Pi on its PATH, for the desktop app and adam's server.";
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      if isDarwin
      then [t3AppCli] ++ lib.optionals cfg.android.enable [pkgs.nodejs pkgs.ffmpeg-headless]
      else [cfg.t3code] ++ lib.optional cfg.t3Desktop cfg.t3code.desktop;

    home.sessionVariables = lib.mkIf (!isDarwin) {
      T3CODE_CLOUDFLARED_PATH = lib.getExe pkgs.cloudflared;
    };

    agents.configFiles = {
      ".t3/userdata/settings.json" = {
        # The flake updates providers. Clear the old OpenCode 2 binary override.
        remove = ["providerInstances.opencode.config.binaryPath"];
        settings = {
          enableProviderUpdateChecks = false;
          # Override saved choices on machines that previously used another agent.
          providerInstances = lib.genAttrs ["pi" "codex" "claudeAgent" "opencode"] (driver: {
            inherit driver;
            enabled = driver == "pi";
          });
        };
      };
      ".t3/userdata/client-settings.json" = lib.mkIf (cfg.t3Desktop && !isDarwin) {
        settings.keepRunningInTray = true;
      };
    };
  };
}
