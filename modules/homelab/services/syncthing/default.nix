{
  config,
  lib,
  ...
}: let
  cfg = config.services.homelab.syncthing;
  domain = "sync.${config.services.homelab.domains.zekurio}";
  port = 8384;
in {
  options.services.homelab.syncthing = {
    enable = lib.mkEnableOption "Syncthing file synchronization hub with Caddy integration";

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/tank/syncthing";
      description = "Directory Syncthing stores synced folders in. The host provides it.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.syncthing = {
      enable = true;
      dataDir = cfg.dataDir;
      # Keep Syncthing's SQLite index and config on the SSD instead of
      # churning the ZFS mirror and its snapshots.
      configDir = "/var/lib/syncthing";
      guiAddress = "127.0.0.1:${toString port}";
      openDefaultPorts = true;
      # Keep devices and folders GUI-managed until peer IDs are declared.
      overrideDevices = false;
      overrideFolders = false;
      settings = {
        # Caddy proxies the private vhost to loopback with its own Host header.
        gui.insecureSkipHostcheck = true;
        options.urAccepted = -1;
      };
    };

    systemd.services.syncthing.serviceConfig = {
      StateDirectory = "syncthing";
      StateDirectoryMode = "0700";
    };

    # Private: Syncthing's web UI is only reachable from the LAN and WireGuard.
    services.homelab.caddy.virtualHosts.syncthing = {
      inherit domain;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
