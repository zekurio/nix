{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents.browser;
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;
  # The absolute store path reaches the wrapped binary (with
  # OPENCODE_BROWSER_AUTO_UPDATE=off) even under GUI launches that do not
  # inherit an interactive shell PATH.
  browseExe = lib.getExe inputs.llm-agents.packages.${system}.opencode-browse;
in {
  options.agents.browser.enable =
    lib.mkEnableOption "opencode-browse MCP for driving the logged-in Helium browser"
    // {
      default = config.agents.desktop || isDarwin;
    };

  config = lib.mkIf cfg.enable {
    agents.mcpServers.browse = {
      command = browseExe;
      args = ["mcp"];
    };
  };
}
