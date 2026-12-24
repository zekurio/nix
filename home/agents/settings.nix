{
  config,
  lib,
  ...
}: {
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

    ".t3/userdata/settings.json" = {
      settings = {
        # T3 Code updates a provider with the provider's own updater, which
        # would install a copy beside the Nix build. With update checks off,
        # T3 Code never reports a provider as outdated, and flake.lock moves
        # the CLIs instead.
        enableProviderUpdateChecks = false;
        # opencode asks for every shell command in every mode below Full
        # access, and MCP-launched threads inherit the caller's mode, so pin
        # the default. A project default set in T3 still overrides this.
        defaultRuntimeMode = "full-access";
        # T3 Code's agents here. The opencode driver ships disabled.
        providerInstances = {
          codex = {
            driver = "codex";
            enabled = true;
          };
          claudeAgent = {
            driver = "claudeAgent";
            enabled = true;
          };
          opencode = {
            driver = "opencode";
            enabled = true;
            # llm-agents names OpenCode 2's binary opencode2, and T3 Code runs
            # `opencode` unless the instance names another binary.
            config.binaryPath = "opencode2";
          };
        };
      };
      remove = ["providerInstances.pi"];
    };

    # SSH forwards each desktop server from loopback to Adam.
    ".t3/userdata/desktop-settings.json" = lib.mkIf config.agents.desktop {
      settings.serverExposureMode = "local-only";
      remove = ["tailscaleServeEnabled"];
    };
  };
}
