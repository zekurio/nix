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

  mergeJson =
    pkgs.writers.writeGuileBin "merge-json" {
      libraries = [pkgs.guile-json];
    } ''
      ${builtins.readFile ./merge_json.scm}
      (main (command-line))
    '';

  pinned = builtins.fromJSON (builtins.readFile ./versions.json);

  # Nix's builtins.compareVersions sorts `-alpha`/`-beta` ahead of the matching
  # final release. Compare core segments first and treat a missing prerelease
  # suffix as newer than any prerelease suffix.
  versionNewer = a: b: let
    split = v: let
      m = builtins.match "([^+-]+)(-([^+]+))?.*" v;
    in {
      core = builtins.elemAt m 0;
      pre = builtins.elemAt m 2;
    };
    va = split a;
    vb = split b;
    coreCmp = builtins.compareVersions va.core vb.core;
  in
    if coreCmp != 0
    then coreCmp > 0
    else if va.pre == vb.pre
    then false
    else if va.pre == null
    then true
    else if vb.pre == null
    then false
    else builtins.compareVersions va.pre vb.pre > 0;

  # Override an llm-agents CLI only while versions.json is strictly ahead;
  # once llm-agents catches up, fall back to its cached build.
  preferNewer = pkg: pin: buildOverride:
    if versionNewer pin.version pkg.version
    then buildOverride pin
    else pkg;

  nodePlatforms = {
    x86_64-linux = "linux-x64";
    aarch64-darwin = "darwin-arm64";
  };
  nodePlatform = nodePlatforms.${system};

  antigravityCli = preferNewer llmAgents.antigravity-cli pinned.antigravity-cli (pin:
    llmAgents.antigravity-cli.overrideAttrs {
      inherit (pin) version;
      src = pkgs.fetchurl {
        url = pin.urls.${system};
        hash = pin.hashes.${system};
      };
    });

  claudeCode = preferNewer llmAgents.claude-code pinned.claude-code (pin:
    llmAgents.claude-code.overrideAttrs {
      inherit (pin) version;
      src = pkgs.fetchurl {
        url = "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases/${pin.version}/${nodePlatform}/claude";
        hash = pin.hashes.${system};
      };
    });

  # llm-agents builds Codex from Rust source (with a ~12 GiB peak), which lags
  # behind upstream and exceeds adam's build cgroup; fetch upstream's prebuilt
  # package tarball instead whenever versions.json is ahead.
  codex = preferNewer llmAgents.codex pinned.codex (pin:
    pkgs.callPackage ./_codex.nix {
      inherit (pin) version hashes;
    });

  opencode2 = preferNewer llmAgents.opencode2 pinned.opencode2 (pin:
    llmAgents.opencode2.overrideAttrs {
      inherit (pin) version;
      src = pkgs.fetchurl {
        url = "https://registry.npmjs.org/@opencode/cli-${nodePlatform}/-/cli-${nodePlatform}-${pin.version}.tgz";
        hash = pin.hashes.${system};
      };
    });

  clis = [
    antigravityCli
    claudeCode
    codex
    opencode2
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
    ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.bubblewrap
    ++ lib.optional cfg.browser.enable llmAgents.opencode-browse;
in {
  options.agents = {
    enable =
      lib.mkEnableOption "coding agent CLIs, T3 Code, skills and tool defaults"
      // {
        default = true;
      };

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

  # Codex pins the managed app-server separately. Updating from the CLI
  # restarts a running daemon, so skip matching versions and unconfigured hosts.
  config = lib.mkIf cfg.enable {
    home.activation.codexDaemon = lib.hm.dag.entryAfter ["writeBoundary"] ''
      if [ -L "''${CODEX_HOME:-$HOME/.codex}/packages/app-server-daemon/current" ]; then
        if daemonInfo=$(${lib.getExe codex} app-server daemon version); then
          if ${lib.getExe pkgs.jq} -e '
            .cliVersion != .managedCodexVersion or
            (.status == "running" and .cliVersion != .appServerVersion)
          ' <<< "$daemonInfo" >/dev/null; then
            # A restarted daemon inherits its parent's PATH and cgroup. Use the
            # user manager so the next Home Manager restart won't kill it.
            update=(${lib.getExe codex} app-server daemon update --from-cli --yes)
            ${lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
        export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
        update=(${pkgs.systemd}/bin/systemd-run --user --collect --property=ExitType=cgroup
          --setenv=CODEX_HOME="''${CODEX_HOME:-$HOME/.codex}" "''${update[@]}")
      ''}
            run "''${update[@]}" ||
              echo "Could not sync the Codex daemon with the CLI" >&2
          fi
        else
          echo "Could not check the Codex daemon version" >&2
        fi
      fi
    '';

    home.packages =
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
  };
}
