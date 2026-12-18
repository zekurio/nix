{
  config,
  lib,
  ...
}: let
  # flake.lock moves the CLI; opencode's own updater cannot replace a store
  # path. OpenCode 2 also reads v1's `autoupdate`, but `update` is its own
  # key and wins over it, so the v1 key comes out.
  settings.update = "disable";
in {
  config = lib.mkIf config.agents.enable {
    # opencode may write its config itself, so merge the keys in instead of
    # owning the file.
    home.activation.opencodeSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run ${lib.getExe config.agents.mergeJson} \
        --file ${lib.escapeShellArg "${config.xdg.configHome}/opencode/opencode.json"} \
        --settings ${lib.escapeShellArg (builtins.toJSON settings)} \
        --delete autoupdate
    '';
  };
}
