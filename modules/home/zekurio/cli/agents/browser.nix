{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents.browser;
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;
  browseExe = lib.getExe inputs.llm-agents.packages.${system}.opencode-browse;
  mergeJson = lib.getExe config.agents.mergeJson;

  # Each CLI writes its own mutable config file, so merge the server entry in
  # rather than owning the file. The absolute store path reaches the wrapped
  # binary (with OPENCODE_BROWSER_AUTO_UPDATE=off) even under GUI launches that
  # do not inherit an interactive shell PATH.
  claudeMcp.mcpServers.browse = {
    type = "stdio";
    command = browseExe;
    args = ["mcp"];
  };

  opencodeMcp.mcp.servers.browse = {
    type = "local";
    command = [browseExe "mcp"];
  };

  agyMcp.mcpServers.browse = {
    command = browseExe;
    args = ["mcp"];
  };
in {
  options.agents.browser = {
    headless =
      lib.mkEnableOption "agent-browser for headless web testing"
      // {
        default = true;
      };

    personal =
      lib.mkEnableOption "opencode-browse MCP for driving the logged-in Helium browser"
      // {
        default = config.agents.desktop || isDarwin;
      };
  };

  config = {
    # Shorten the default 1h daemon idle timeout so headless Chromium processes
    # do not sit in adam's 8G T3 Code cgroup long after a check finishes.
    home.file.".agent-browser/config.json" = lib.mkIf cfg.headless {
      source = (pkgs.formats.json {}).generate "agent-browser-config.json" {
        idleTimeout = "15m";
      };
    };

    home.activation.browseMcp = lib.mkIf cfg.personal (
      lib.hm.dag.entryAfter ["writeBoundary" "opencodeSettings"] ''
        run ${mergeJson} \
          --file ${lib.escapeShellArg "${config.home.homeDirectory}/.claude.json"} \
          --settings ${lib.escapeShellArg (builtins.toJSON claudeMcp)}
        run ${mergeJson} \
          --file ${lib.escapeShellArg "${config.xdg.configHome}/opencode/opencode.json"} \
          --settings ${lib.escapeShellArg (builtins.toJSON opencodeMcp)}
        run ${mergeJson} \
          --file ${lib.escapeShellArg "${config.home.homeDirectory}/.gemini/config/mcp_config.json"} \
          --settings ${lib.escapeShellArg (builtins.toJSON agyMcp)}
      ''
    );
  };
}
