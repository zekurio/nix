{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) codex;
  cli = lib.getExe codex;
in {
  config = lib.mkIf config.agents.enable {
    home.packages = [codex];

    # The daemon has its own package pin. Its version RPC needs a live socket,
    # so compare the binaries first, even on first install or while stopped.
    home.activation.codexDaemon = lib.hm.dag.entryAfter ["writeBoundary"] ''
      codexHome="''${CODEX_HOME:-$HOME/.codex}"
      if ! [[ "$codexHome/packages/app-server-daemon/current/bin/codex" -ef ${cli} ]] ||
        (${cli} app-server daemon version 2>/dev/null | ${lib.getExe pkgs.jq} -e '
          .status == "running" and .appServerVersion != .cliVersion
        ' >/dev/null); then
        update=(${cli} app-server daemon update --from-cli --yes)
        # Keep a restarted daemon out of the Home Manager service's cgroup.
        ${lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
        # Codex requires an explicit CODEX_HOME to exist on first activation.
        run mkdir -p -m 700 "$codexHome"
        export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
        update=(${pkgs.systemd}/bin/systemd-run --user --collect --property=ExitType=cgroup
          --setenv=CODEX_HOME="$codexHome" "''${update[@]}")
      ''}
        run "''${update[@]}"
      fi
    '';
  };
}
