{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.alloy;
  domain = "clips.${config.services.homelab.domains.zekurio}";
  port = 2552;
  # The module's default, 3003, is Immich's classifier.
  mlPort = 2553;
  storageDirs = {
    clips = "/tank/alloy/clips";
    thumbnails = "/var/lib/alloy/assets/thumbnails";
    assets = "/var/lib/alloy/assets/users";
  };
in {
  imports = [
    inputs.alloy.nixosModules.default
  ];

  options.services.homelab.alloy = {
    enable = lib.mkEnableOption "Alloy self-hosted clip server";
  };

  config = lib.mkIf cfg.enable {
    services.alloy-server = {
      enable = true;
      inherit port;
      publicServerUrl = "https://${domain}";
      # Caddy is the only proxy and dials Alloy over loopback. Caddy itself
      # trusts no upstream proxy, so it replaces X-Forwarded-For with the
      # peer it saw and that header always carries the real client address.
      trustedProxies = ["127.0.0.1"];
      ffmpegPackage = pkgs.jellyfin-ffmpeg;
      accelerationDevices = ["/dev/dri/renderD128"];
      environment = {
        LIBVA_DRIVER_NAME = "iHD";
        ALLOY_DEFAULT_STORAGE_QUOTA_BYTES = "16106127360";
      };
      environmentFile = config.sops.secrets.alloy_env.path;

      storage.fs = {
        clipsPath = storageDirs.clips;
        thumbnailsPath = storageDirs.thumbnails;
        assetsPath = storageDirs.assets;
      };

      # Game suggestions at upload. The classifier downloads the model that
      # Settings → Administration → Game suggestions names from Hugging Face.
      machineLearning = {
        enable = true;
        port = mlPort;
      };
    };

    systemd.services.alloy-storage-dirs = let
      user = config.services.alloy-server.user;
      group = config.services.alloy-server.group;
      dirs = [
        "/tank/alloy"
        storageDirs.clips
        "/var/lib/alloy/assets"
        storageDirs.thumbnails
        storageDirs.assets
      ];
      createDirs = pkgs.writeShellApplication {
        name = "alloy-storage-dirs";
        runtimeInputs = [pkgs.coreutils];
        text = ''
          install -d -m 0750 -o ${lib.escapeShellArg user} -g ${lib.escapeShellArg group} ${lib.escapeShellArgs dirs}
        '';
      };
    in {
      description = "Create Alloy storage directories";
      requires = ["tank-datasets.service"];
      after = ["tank-datasets.service"];
      before = ["alloy-server.service"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe createDirs;
      };
    };

    systemd.services.alloy-server = {
      requires = ["alloy-storage-dirs.service"];
      after = ["alloy-storage-dirs.service"];
    };

    sops.secrets.alloy_env = {
      owner = config.services.alloy-server.user;
      group = config.services.alloy-server.group;
      mode = "0400";
      # EnvironmentFile is read once at start, so a rotated secret would
      # otherwise stay unused until an unrelated restart.
      restartUnits = ["alloy-server.service"];
    };

    services.homelab.caddy.virtualHosts."alloy" = {
      inherit domain;
      public = true;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
