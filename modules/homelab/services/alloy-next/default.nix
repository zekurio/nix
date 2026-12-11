{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.alloy-next;
  prod = config.services.alloy-server;
  next = config.services.alloy-next;
  domain = "clips-next.${config.services.homelab.domains.zekurio}";
  port = 2553;
  # The module's default, 3003, is Immich's classifier.
  mlPort = 2554;
  # Same layout as production: clips on the pool, the small files on NVMe.
  storageDirs = {
    clips = "/tank/alloy-next/clips";
    thumbnails = "/var/lib/alloy-next/assets/thumbnails";
    assets = "/var/lib/alloy-next/assets/users";
  };

  seed = pkgs.writeShellApplication {
    name = "alloy-next-seed";
    runtimeInputs = [
      pkgs.rsync
      pkgs.util-linux
      config.services.postgresql.finalPackage
      config.systemd.package
    ];
    text = ''
      systemctl stop alloy-next.service

      # pg_dump reads one snapshot, so production keeps running. The copy is
      # at production's schema; the Go server migrates it when it starts.
      runuser -u postgres -- psql -v ON_ERROR_STOP=1 -q -d postgres \
        -c 'drop database if exists "${next.database.name}" with (force)' \
        -c 'create database "${next.database.name}" owner "${next.database.user}"'
      runuser -u postgres -- pg_dump --no-owner --no-acl ${lib.escapeShellArg prod.database.name} \
        | runuser -u ${lib.escapeShellArg next.user} -- psql -v ON_ERROR_STOP=1 -q -d ${lib.escapeShellArg next.database.name}

      runuser -u ${lib.escapeShellArg next.user} -- psql -v ON_ERROR_STOP=1 -q -d ${lib.escapeShellArg next.database.name} <<'SQL'
      -- The copy must not announce clips to production's webhook targets.
      update webhook set enabled = false;
      -- Sessions and sign-in ceremonies are bound to production's origin.
      delete from auth_session;
      delete from auth_challenge;
      SQL

      copy() {
        rsync -a --delete --chown=${lib.escapeShellArg "${next.user}:${next.group}"} "$1/" "$2/"
      }
      copy ${lib.escapeShellArg prod.storage.fs.clipsPath} ${lib.escapeShellArg storageDirs.clips}
      copy ${lib.escapeShellArg prod.storage.fs.thumbnailsPath} ${lib.escapeShellArg storageDirs.thumbnails}
      copy ${lib.escapeShellArg prod.storage.fs.assetsPath} ${lib.escapeShellArg storageDirs.assets}

      systemctl start alloy-next.service
    '';
  };
in {
  imports = [
    (inputs.alloy-next.lib.nixosModule {name = "alloy-next";})
  ];

  options.services.homelab.alloy-next = {
    enable = lib.mkEnableOption "Alloy's Go server and SolidJS web app, on a copy of the production data";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.homelab.alloy.enable;
        message = "services.homelab.alloy-next copies its data and settings from services.homelab.alloy.";
      }
    ];

    # Its own user, database and directories: nothing it does can reach
    # production's rows or files.
    services.alloy-next = {
      enable = true;
      implementation = "go";
      inherit port;
      user = "alloy-next";
      group = "alloy-next";
      stateDir = "/var/lib/alloy-next";
      database = {
        name = "alloy-next";
        user = "alloy-next";
      };
      publicServerUrl = "https://${domain}";
      # Caddy is the only proxy and dials Alloy over loopback, as for
      # production.
      trustedProxies = ["127.0.0.1"];
      ffmpegPackage = pkgs.jellyfin-ffmpeg;
      accelerationDevices = ["/dev/dri/renderD128"];
      environment = {
        inherit (prod.environment) LIBVA_DRIVER_NAME ALLOY_DEFAULT_STORAGE_QUOTA_BYTES;
      };
      # Production's file: the SteamGridDB key in it is all the Go server
      # reads. systemd loads it as root, so its owner does not matter.
      environmentFile = config.sops.secrets.alloy_env.path;

      storage.fs = {
        clipsPath = storageDirs.clips;
        thumbnailsPath = storageDirs.thumbnails;
        assetsPath = storageDirs.assets;
      };

      # Game suggestions at upload. The model is placed by hand (README:
      # Install the Alloy game classifier's model).
      machineLearning = {
        enable = true;
        port = mlPort;
      };
    };

    sops.secrets.alloy_env.restartUnits = ["alloy-next.service"];

    systemd.services.alloy-next-storage-dirs = let
      dirs = [
        "/tank/alloy-next"
        storageDirs.clips
        "/var/lib/alloy-next/assets"
        storageDirs.thumbnails
        storageDirs.assets
      ];
      createDirs = pkgs.writeShellApplication {
        name = "alloy-next-storage-dirs";
        runtimeInputs = [
          pkgs.coreutils
          config.boot.zfs.package
        ];
        text = ''
          # Created here, not by tank-datasets: a change to that unit
          # restarts every service that requires it. The 10G come out of
          # the headroom its quotas leave on the pool.
          if ! zfs list -H -o name tank/alloy-next >/dev/null 2>&1; then
            zfs create tank/alloy-next
          fi
          zfs set quota=10G recordsize=1M tank/alloy-next
          install -d -m 0750 -o ${lib.escapeShellArg next.user} -g ${lib.escapeShellArg next.group} ${lib.escapeShellArgs dirs}
        '';
      };
    in {
      description = "Create the Alloy test instance's dataset and storage directories";
      # For the imported pool, as production's unit.
      requires = ["tank-datasets.service"];
      after = ["tank-datasets.service"];
      before = ["alloy-next.service"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe createDirs;
      };
    };

    systemd.services.alloy-next = {
      requires = ["alloy-next-storage-dirs.service"];
      after = ["alloy-next-storage-dirs.service"];
    };

    # Started by hand (README: Refresh the Alloy test instance). It throws
    # away everything in the test instance, so nothing pulls it in.
    systemd.services.alloy-next-seed = {
      description = "Replace the Alloy test instance's data with a copy of production";
      requires = ["postgresql.target" "alloy-next-storage-dirs.service"];
      after = ["postgresql.target" "alloy-next-storage-dirs.service"];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe seed;
      };
    };

    # Private: it serves a copy of production's accounts and clips.
    services.homelab.caddy.virtualHosts."alloy-next" = {
      inherit domain;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
