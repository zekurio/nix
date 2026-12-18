{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents.computerUse;
  server = pkgs.callPackage ./_computer-use.nix {};
in {
  options.agents.computerUse.enable =
    lib.mkEnableOption "Zavora desktop control over MCP"
    // {
      default = config.agents.desktop || pkgs.stdenv.hostPlatform.isDarwin;
    };

  config = lib.mkIf cfg.enable {
    # Claude Code reserves the name `computer-use` and skips a server under it.
    agents.mcpServers.zavora = {
      command = lib.getExe server;
      # Without the session the server assumes X11 and cannot reach Hyprland,
      # grim or ydotoold.
      envVars = lib.optionals pkgs.stdenv.hostPlatform.isLinux [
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
  };
}
