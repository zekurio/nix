{...}: {
  agents.configFiles = {
    # Synced claude.ai skills and built-in skills inject thousands of tokens of
    # routing descriptions into every turn; keep only the user skills linked
    # from instructions.nix visible to the model.
    ".claude/settings.json".settings = {
      syncClaudeAiSkills = false;
      syncClaudeAiPlugins = false;
      disableBundledSkills = true;
    };

    # flake.lock moves the CLI; opencode's own updater cannot replace a store
    # path. OpenCode 2 also reads v1's `autoupdate`, but `update` is its own
    # key and wins over it, so the v1 key comes out.
    ".config/opencode/opencode.json" = {
      settings.update = "disable";
      remove = ["autoupdate"];
    };
  };
}
