{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.funkbild;
  domain = "clips.${config.services.homelab.domains.zekurio}";
  port = 2552;
  # The module's default, 3003, is Immich's classifier.
  mlPort = 2553;
in {
  imports = [
    inputs.funkbild.nixosModules.default
  ];

  options.services.homelab.funkbild.enable =
    lib.mkEnableOption "Funkbild self-hosted clip server";

  config = lib.mkIf cfg.enable {
    services.funkbild-server = {
      enable = true;
      inherit port;
      publicServerUrl = "https://${domain}";
      # Caddy is the only proxy and dials Funkbild over loopback. Caddy itself
      # trusts no upstream proxy, so it replaces X-Forwarded-For with the
      # peer it saw and that header always carries the real client address.
      trustedProxies = ["127.0.0.1"];
      ffmpegPackage = pkgs.jellyfin-ffmpeg;
      accelerationDevices = ["/dev/dri/renderD128"];
      environment = {
        LIBVA_DRIVER_NAME = "iHD";
        FUNKBILD_DEFAULT_STORAGE_QUOTA_BYTES = "16106127360";
      };
      environmentFile = config.sops.secrets.funkbild_env.path;

      storage.fs = {
        clipsPath = "/tank/funkbild/clips";
        thumbnailsPath = "/var/lib/funkbild/assets/thumbnails";
        assetsPath = "/var/lib/funkbild/assets/users";
      };

      # Game suggestions at upload. The classifier downloads the model that
      # Settings → Administration → Game suggestions names from Hugging Face.
      machineLearning = {
        enable = true;
        port = mlPort;
      };
    };

    services.homelab.datasets.funkbild = {
      quota = "200G";
      recordsize = "1M";
      snapshots = "week";
      requiredBy = ["funkbild-server"];
    };

    systemd.services.funkbild-server.serviceConfig = {
      MemoryHigh = "512M";
      MemoryMax = "1G";
      Nice = 5;
      IOWeight = 50;
    };
    # The loaded model takes about 1.1G; it is dropped after five idle minutes.
    systemd.services.funkbild-server-ml.serviceConfig = {
      MemoryHigh = "1536M";
      MemoryMax = "2G";
      Nice = 10;
      IOWeight = 50;
    };

    sops.secrets.funkbild_env = {
      owner = config.services.funkbild-server.user;
      group = config.services.funkbild-server.group;
      mode = "0400";
      # EnvironmentFile is read once at start, so a rotated secret would
      # otherwise stay unused until an unrelated restart.
      restartUnits = ["funkbild-server.service"];
    };

    services.homelab.caddy.virtualHosts.funkbild = {
      inherit domain;
      public = true;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
