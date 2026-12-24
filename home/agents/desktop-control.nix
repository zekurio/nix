# MCP servers that act in the user's desktop session. They only make sense on
# machines with one.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux system;
  inherit (inputs.llm-agents.packages.${system}) opencode-browse;
in {
  options.agents.desktopControl.enable =
    lib.mkEnableOption "MCP servers for the desktop, the logged-in browser and 1Password"
    // {
      default = config.agents.desktop || isDarwin;
    };

  config = lib.mkIf config.agents.desktopControl.enable {
    # Each command is an absolute path, so GUI launches that do not inherit an
    # interactive shell PATH still find it.
    agents.mcpServers = {
      # Desktop control. Claude Code reserves the name `computer-use` and skips
      # a server under it.
      zavora = {
        command = lib.getExe (pkgs.callPackage ../../packages/computer-use {});
        # Without the session the server assumes X11 and cannot reach Hyprland,
        # grim or ydotoold.
        envVars = lib.optionals isLinux [
          "DBUS_SESSION_BUS_ADDRESS"
          "DESKTOP_SESSION"
          "DISPLAY"
          "HYPRLAND_INSTANCE_SIGNATURE"
          "WAYLAND_DISPLAY"
          "XDG_CURRENT_DESKTOP"
          "XDG_DATA_DIRS"
          "XDG_RUNTIME_DIR"
          "XDG_SESSION_TYPE"
          "YDOTOOL_SOCKET"
        ];
      };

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

    # The order decides T3 Code's hash. Last keeps it cached across hosts.
    agents.packages = lib.mkAfter [opencode-browse];

    agents.instructions = ''
      For tasks that need the user's logged-in Helium browser or open tabs, use
      the `browse` MCP server.

      For managing 1Password Developer Environments or mounting `.env` files
      from 1Password, use the `1password` MCP server.
    '';
  };
}
