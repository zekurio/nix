# MCP servers that act in the user's desktop session. They only make sense on
# machines with one.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;
  inherit (inputs.llm-agents.packages.${system}) opencode-browse;

  # Each command is an absolute path, so GUI launches that do not inherit an
  # interactive shell PATH still find it.
  servers = {
    zavora.command = lib.getExe (pkgs.callPackage ../../packages/computer-use {});

    # The wrapper sets OPENCODE_BROWSER_AUTO_UPDATE=off.
    browse = {
      command = lib.getExe opencode-browse;
      args = ["mcp"];
    };

    # On Linux the setgid wrapper that satisfies 1Password's SO_PEERCRED
    # check, on macOS the binary inside the Homebrew cask.
    "1password".command =
      if isDarwin
      then "/Applications/1Password.app/Contents/MacOS/1password-mcp"
      else "/run/wrappers/bin/1password-mcp";
  };
in {
  options.agents.desktopControl.enable =
    lib.mkEnableOption "MCP servers for the desktop, the logged-in browser and 1Password"
    // {
      default = isDarwin;
    };

  config = lib.mkIf (config.agents.enable && config.agents.desktopControl.enable) {
    agents.configFiles.".pi/agent/mcp.json".settings.mcpServers = servers;
    programs.zed-editor.userSettings.context_servers = servers;

    home.packages = [opencode-browse];

    agents.instructions = ''
      For tasks that need the user's logged-in Helium browser or open tabs, use
      the `browse` MCP server.

      For managing 1Password Developer Environments or mounting `.env` files
      from 1Password, use the `1password` MCP server.
    '';
  };
}
