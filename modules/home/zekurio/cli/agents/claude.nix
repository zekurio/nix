{
  config,
  lib,
  ...
}: let
  # Synced claude.ai skills and built-in skills inject thousands of tokens of
  # routing descriptions into every turn; keep only the user skills linked from
  # default.nix visible to the model.
  settings = {
    syncClaudeAiSkills = false;
    syncClaudeAiPlugins = false;
    disableBundledSkills = true;
  };
in {
  config = lib.mkIf config.agents.enable {
    # Claude Code writes settings.json itself, so merge the keys in instead of
    # owning the file.
    home.activation.claudeSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run ${lib.getExe config.agents.mergeJson} \
        --file ${lib.escapeShellArg "${config.home.homeDirectory}/.claude/settings.json"} \
        --settings ${lib.escapeShellArg (builtins.toJSON settings)}
    '';
  };
}
