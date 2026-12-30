{
  config,
  lib,
  pkgs,
  ...
}: let
  domain = "photos.${config.services.homelab.domains.zekurio}";
  port = 2283;
in {
  options.services.homelab.immich.enable =
    lib.mkEnableOption "Immich photo management with Caddy integration";

  config = lib.mkIf config.services.homelab.immich.enable {
    services.immich = {
      enable = true;
      # Loopback-only: external access goes through the public Caddy vhost.
      host = "127.0.0.1";
      inherit port;
      openFirewall = false;
      mediaLocation = "/tank/immich";
      settings = {
        backup.database.cronExpression = "5 8 * * *";
        library.scan.cronExpression = "0 9 * * *";
        nightlyTasks.startTime = "09:30";
        # Preserve the twice-monthly and monthly checks set in the UI.
        # Checksum verification stays off unless enabled there.
        integrityChecks = {
          missingFiles.cronExpression = "0 13 1,15 * *";
          untrackedFiles.cronExpression = "0 14 1 * *";
          checksumFiles.cronExpression = "0 15 * * *";
        };
      };
      accelerationDevices = ["/dev/dri/renderD128"];
      machine-learning = {
        enable = true;
        environment = {
          MACHINE_LEARNING_WORKERS = "1";
          # Unload idle ML models after 2m (default 5m) and cap ONNX Runtime
          # threads so batch imports do not saturate all 12 threads on adam.
          MACHINE_LEARNING_MODEL_TTL = "120";
          MACHINE_LEARNING_REQUEST_THREADS = "2";
          MACHINE_LEARNING_MODEL_INTER_OP_THREADS = "1";
          MACHINE_LEARNING_MODEL_INTRA_OP_THREADS = "4";
        };
      };
    };

    # Immich's dump is in Redis 8's RDB format, which Valkey cannot load.
    # Pin Redis explicitly so modules that default to Valkey (such as
    # fluxer-nix) cannot switch the host's Redis package out from under it.
    services.redis.package = pkgs.redis;

    # BullMQ requires noeviction; cap Redis memory so a queue burst cannot grow
    # unboundedly.
    services.redis.servers.immich.settings = {
      maxmemory = "128mb";
      maxmemory-policy = "noeviction";
    };

    services.homelab.datasets.immich = {
      quota = "100G";
      snapshots = "precious";
      requiredBy = ["immich-server"];
    };

    systemd.slices.system-immich.sliceConfig = {
      MemoryHigh = "2G";
      MemoryMax = "3G";
      MemorySwapMax = "1G";
      ManagedOOMMemoryPressure = "kill";
    };
    systemd.services.immich-server = {
      environment.NODE_OPTIONS = "--max-old-space-size=1024";
      serviceConfig = {
        MemoryHigh = "1G";
        MemoryMax = "1536M";
      };
    };
    systemd.services.immich-machine-learning.serviceConfig = {
      MemoryHigh = "1536M";
      MemoryMax = "2G";
      Nice = 10;
      CPUWeight = 20;
      IOWeight = 20;
    };

    environment.systemPackages = [
      pkgs.immich-go
    ];

    services.homelab.caddy.virtualHosts.immich = {
      inherit domain;
      public = true;
      reverseProxy = "127.0.0.1:${toString port}";
    };

    # Hardware transcoding via /dev/dri/renderD128.
    users.users.immich.extraGroups = [
      "video"
      "render"
    ];
  };
}
