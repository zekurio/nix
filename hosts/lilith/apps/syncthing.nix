{config, ...}: let
  home = config.users.users.zekurio.home;
in {
  services.syncthing = {
    enable = true;
    user = "zekurio";
    group = "zekurio";
    dataDir = home;
    configDir = "${home}/.local/state/syncthing";
    openDefaultPorts = true;
    # Keep devices and folders GUI-managed until peer IDs are declared.
    overrideDevices = false;
    overrideFolders = false;
    settings.options.urAccepted = -1;
  };

  # lilith uses de_AT.UTF-8, where XDG_PICTURES_DIR is ~/Bilder.
  systemd.tmpfiles.rules = [
    "d ${home}/Bilder 0755 zekurio zekurio -"
    "d ${home}/Bilder/Wallpapers 0755 zekurio zekurio -"
    "d ${home}/Bilder/Avatars 0755 zekurio zekurio -"
    "d ${home}/.local/state/syncthing 0700 zekurio zekurio -"
  ];
}
