{
  config,
  lib,
  ...
}: {
  # Use the daemon's own UI so launching Paseo never starts a second daemon.
  home-manager.users.zekurio = lib.mkIf config.modules.paseo.enable {
    systemd.user.services.paseo.Service.Environment = ["PASEO_WEB_UI_ENABLED=true"];
    xdg.desktopEntries.paseo = {
      name = "Paseo";
      exec = "helium --app=http://127.0.0.1:6767/";
      icon = "utilities-terminal";
      categories = ["Development"];
    };
  };
}
