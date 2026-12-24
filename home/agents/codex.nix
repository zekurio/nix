{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) codex;
in {
  # Codex pins the managed app-server separately. Updating from the CLI
  # restarts a running daemon, so skip matching versions and unconfigured hosts.
  config = lib.mkIf config.agents.enable {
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
  };
}
