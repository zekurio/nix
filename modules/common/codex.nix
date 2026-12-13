{
  config,
  lib,
  pkgs,
  ...
}: let
  mcpServers =
    lib.mapAttrs (_: srv: {
      inherit (srv) command args;
    })
    config.home-manager.users.zekurio.agents.mcpServers;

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
  environment.etc."codex/config.toml".source =
    (pkgs.formats.toml {}).generate "codex-config.toml" settings;
}
