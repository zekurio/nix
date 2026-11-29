{
  lib,
  pkgs,
  ...
}: let
  python = pkgs.python3.withPackages (ps: [ps.tomli-w]);

  settings = {
    # flake.lock moves the CLI; Codex's own updater cannot replace a store
    # path.
    check_for_update_on_startup = false;
  };
in {
  home.activation.codexConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run env PYTHONDONTWRITEBYTECODE=1 ${lib.getExe python} ${./codex-config.py} \
      --config "$HOME/.codex/config.toml" \
      --settings ${lib.escapeShellArg (builtins.toJSON settings)}
  '';
}
