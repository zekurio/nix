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

  systemd.tmpfiles.rules = [
    "d ${home}/Pictures 0755 zekurio zekurio -"
    "d ${home}/Pictures/Wallpapers 0755 zekurio zekurio -"
    "d ${home}/Pictures/Avatars 0755 zekurio zekurio -"
    "d ${home}/.local/state/syncthing 0700 zekurio zekurio -"
  ];
}
