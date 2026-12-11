{
  config,
  lib,
  ...
}: let
  cfg = config.agents.mcpServers;
  mergeJson = lib.getExe config.agents.mergeJson;

  # Each CLI writes its own mutable config file, so merge the server entries in
  # rather than owning the files.
  claudeMcp.mcpServers =
    lib.mapAttrs (_: srv: {
      type = "stdio";
      inherit (srv) command args;
    })
    cfg;

  opencodeMcp.mcp.servers =
    lib.mapAttrs (_: srv: {
      type = "local";
      command = [srv.command] ++ srv.args;
    })
    cfg;

  agyMcp.mcpServers =
    lib.mapAttrs (_: srv: {
      inherit (srv) command args;
    })
    cfg;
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
        };
      }
    );
    default = {};
    description = "Local stdio MCP servers registered across Claude Code, Codex, opencode, and Antigravity.";
  };

  config = lib.mkIf (cfg != {}) {
    home.activation.agentMcp = lib.hm.dag.entryAfter ["writeBoundary" "opencodeSettings"] ''
      run ${mergeJson} \
        --file ${lib.escapeShellArg "${config.home.homeDirectory}/.claude.json"} \
        --settings ${lib.escapeShellArg (builtins.toJSON claudeMcp)}
      run ${mergeJson} \
        --file ${lib.escapeShellArg "${config.xdg.configHome}/opencode/opencode.json"} \
        --settings ${lib.escapeShellArg (builtins.toJSON opencodeMcp)}
      run ${mergeJson} \
        --file ${lib.escapeShellArg "${config.home.homeDirectory}/.gemini/config/mcp_config.json"} \
        --settings ${lib.escapeShellArg (builtins.toJSON agyMcp)}
    '';
  };
}
