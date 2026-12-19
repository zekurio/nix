{
  config,
  lib,
  pkgs,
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

  # Claude Code reserves `computer-use` and skips a server under that name, so
  # Zavora moved to `zavora`. The merge never removes entries, and opencode and
  # Antigravity would start a second copy from the old one. Remove this once
  # lilith and sachiel have rebuilt.
  retired = ["computer-use"];
  deleteRetired = prefix:
    lib.concatMapStringsSep " " (name: "--delete ${lib.escapeShellArg "${prefix}.${name}"}") retired;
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

  config = lib.mkIf (cfg != {}) {
    home.activation.agentMcp = lib.hm.dag.entryAfter ["writeBoundary" "opencodeSettings"] ''
      # merge-json uses atomic rename. Keep the persistence symlink in place.
      claudeFile=${lib.escapeShellArg "${config.home.homeDirectory}/.claude.json"}
      if [[ -L "$claudeFile" ]]; then
        claudeFile=$(${pkgs.coreutils}/bin/realpath -m "$claudeFile")
      fi
      run ${mergeJson} \
        --file "$claudeFile" \
        --settings ${lib.escapeShellArg (builtins.toJSON claudeMcp)} \
        ${deleteRetired "mcpServers"}
      run ${mergeJson} \
        --file ${lib.escapeShellArg "${config.xdg.configHome}/opencode/opencode.json"} \
        --settings ${lib.escapeShellArg (builtins.toJSON opencodeMcp)} \
        ${deleteRetired "mcp.servers"}
      run ${mergeJson} \
        --file ${lib.escapeShellArg "${config.home.homeDirectory}/.gemini/config/mcp_config.json"} \
        --settings ${lib.escapeShellArg (builtins.toJSON agyMcp)} \
        ${deleteRetired "mcpServers"}
    '';
  };
}
