{
  config,
  lib,
  pkgs,
  ...
}: let
  enabled =
    config.modules.homeManager.enable
    && config.home-manager.users.zekurio.agents.enable;
  mcpServers =
    lib.mapAttrs (_: srv:
      {
        inherit (srv) command args;
      }
      // lib.optionalAttrs (srv.envVars != []) {env_vars = srv.envVars;})
    (
      if enabled
      then config.home-manager.users.zekurio.agents.mcpServers
      else {}
    );

  settings =
    {
      # flake.lock moves the CLI; Codex's own updater cannot replace a store
      # path.
      check_for_update_on_startup = false;
      approvals_reviewer = "auto_review";
    }
    // lib.optionalAttrs (mcpServers != {}) {mcp_servers = mcpServers;};
in {
  # Codex layers /etc/codex/config.toml under ~/.codex/config.toml on both
  # Linux and macOS, so Nix owns shared defaults and MCP servers as a read-only
  # store file while Codex keeps writing trusted projects and /model choices to
  # ~/.codex/config.toml.
  environment.etc."codex/config.toml" = lib.mkIf enabled {
    source = (pkgs.formats.toml {}).generate "codex-config.toml" settings;
  };
}
