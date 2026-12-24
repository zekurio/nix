{
  config,
  lib,
  ...
}: let
  servers = config.agents.mcpServers;

  # Claude Code reserves `computer-use` and skips a server under that name, so
  # Zavora moved to `zavora`. The merge never removes entries, and opencode and
  # Antigravity would start a second copy from the old one. Remove this once
  # lilith and sachiel have rebuilt.
  retired = ["computer-use"];
in {
  options.agents.mcpServers = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          command = lib.mkOption {
            type = lib.types.str;
            description = "Absolute path to the stdio MCP server executable.";
          };
          args = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            description = "Arguments passed to the MCP server executable.";
          };
          envVars = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            description = ''
              Environment variables Codex forwards to the server. Codex starts
              stdio servers with a minimal environment; the other agents pass
              theirs through.
            '';
          };
        };
      }
    );
    default = {};
    description = "Local stdio MCP servers registered across Claude Code, Codex, opencode, and Antigravity.";
  };

  # Codex gets its servers from modules/common/codex.nix.
  config.agents.configFiles = lib.mkIf (servers != {}) {
    ".claude.json" = {
      settings.mcpServers =
        lib.mapAttrs (_: server: {
          type = "stdio";
          inherit (server) command args;
        })
        servers;
      remove = map (name: "mcpServers.${name}") retired;
    };

    ".config/opencode/opencode.json" = {
      settings.mcp.servers =
        lib.mapAttrs (_: server: {
          type = "local";
          command = [server.command] ++ server.args;
        })
        servers;
      remove = map (name: "mcp.servers.${name}") retired;
    };

    # Antigravity
    ".gemini/config/mcp_config.json" = {
      settings.mcpServers = lib.mapAttrs (_: server: {inherit (server) command args;}) servers;
      remove = map (name: "mcpServers.${name}") retired;
    };
  };
}
