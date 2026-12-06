{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents;
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;
  llmAgents = inputs.llm-agents.packages.${system};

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

  mergeJson = pkgs.writers.writeBabashkaBin "merge-json" {} (builtins.readFile ./merge_json.bb);

  clis = [
    llmAgents.antigravity-cli
    llmAgents.claude-code
    llmAgents.opencode2
  ];

  # Tools agents reach for first; without them they fail and retry via `nix run`.
  tools =
    [
      pkgs.fd
      pkgs.file
      pkgs.imagemagick
      pkgs.jq
      pkgs.python3
      pkgs.ripgrep
      pkgs.sqlite
      pkgs.unzip
      pkgs.yq-go
    ]
    ++ lib.optional cfg.browser.enable llmAgents.opencode-browse;
in {
  options.agents = {
    desktop = lib.mkEnableOption "the T3 Code desktop app";

    mergeJson = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = mergeJson;
      description = "Atomic, locked JSON config merger used by agent Home Manager activations.";
    };

    t3code = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      # providerPackages replaces llm-agents' default providers, which would
      # otherwise put every agent it packages on T3 Code's PATH. GUI launches
      # and systemd services do not inherit the interactive shell PATH, so
      # it carries the tools as well.
      default = llmAgents.t3code.override {
        providerPackages =
          [
            pkgs.git
            pkgs.gh
            pkgs.openssh
          ]
          ++ clis
          ++ tools
          # T3 Code installs its device hub with npm and encodes an
          # emulator's screen with ffmpeg's libx264.
          ++ lib.optionals cfg.android.enable [
            pkgs.nodejs
            pkgs.ffmpeg-headless
          ];
      };
      description = "T3 Code with the agent CLIs on its PATH, for the desktop app and adam's server.";
    };
  };

  config.home.packages =
    clis
    ++ tools
    ++ [
      (
        if isDarwin
        then t3AppCli
        else cfg.t3code
      )
    ]
    # llm-agents' t3code-desktop wraps the default build, so take the
    # desktop output of this one instead.
    ++ lib.optional cfg.desktop cfg.t3code.desktop;
}
