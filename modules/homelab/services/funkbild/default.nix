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
  storageDirs = {
    clips = "/tank/funkbild/clips";
    thumbnails = "/var/lib/funkbild/assets/thumbnails";
    assets = "/var/lib/funkbild/assets/users";
  };
in {
  imports = [
    inputs.funkbild.nixosModules.default
  ];

  options.services.homelab.funkbild = {
    enable = lib.mkEnableOption "Funkbild self-hosted clip server";
  };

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

    systemd.services.funkbild-storage-dirs = let
      user = config.services.funkbild-server.user;
      group = config.services.funkbild-server.group;
      dirs = [
        "/tank/funkbild"
        storageDirs.clips
        "/var/lib/funkbild/assets"
        storageDirs.thumbnails
        storageDirs.assets
      ];
      createDirs = pkgs.writeShellApplication {
        name = "funkbild-storage-dirs";
        runtimeInputs = [pkgs.coreutils];
        text = ''
          install -d -m 0750 -o ${lib.escapeShellArg user} -g ${lib.escapeShellArg group} ${lib.escapeShellArgs dirs}
        '';
      };
    in {
      description = "Create Funkbild storage directories";
      requires = ["tank-datasets.service"];
      after = ["tank-datasets.service"];
      before = ["funkbild-server.service"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe createDirs;
      };
    };

    systemd.services.funkbild-server = {
      requires = ["funkbild-storage-dirs.service"];
      after = ["funkbild-storage-dirs.service"];
    };

    sops.secrets.funkbild_env = {
      owner = config.services.funkbild-server.user;
      group = config.services.funkbild-server.group;
      mode = "0400";
      # EnvironmentFile is read once at start, so a rotated secret would
      # otherwise stay unused until an unrelated restart.
      restartUnits = ["funkbild-server.service"];
    };

    services.homelab.caddy.virtualHosts."funkbild" = {
      inherit domain;
      public = true;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
