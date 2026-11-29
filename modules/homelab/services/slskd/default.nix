{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.slskd;
  downloadsRoot = config.services.homelab.mediaShare.downloadsRoot;
  domain = config.services.homelab.domains.admin;
  webPort = 5030;
  listenPort = 50300;
  mediaShare = config.services.homelab.mediaShare;
  musicDir = mediaShare.musicDir;
  downloadsDir = "${downloadsRoot}/complete/slskd";
  incompleteDir = "${downloadsRoot}/incomplete/slskd";
  profilePicture = "/var/lib/slskd/profile.jpg";

  cleanEmptyDirs = pkgs.writeShellApplication {
    name = "slskd-clean-empty-directories";
    runtimeInputs = [pkgs.findutils];
    text = ''
      for dir in ${lib.escapeShellArgs [downloadsDir incompleteDir]}; do
        [ -d "$dir" ] || continue
        find "$dir" -depth -mindepth 1 -type d -empty -mmin +1440 -delete
      done
    '';
  };
in {
  options.services.homelab.slskd = {
    enable = lib.mkEnableOption "slskd Soulseek daemon with Caddy integration";
    baseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString webPort}/slskd";
      description = "URL other services use to reach the slskd API.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.slskd = {
      enable = true;
      environmentFile = config.sops.secrets.slskd_env.path;
      openFirewall = true;
      settings = {
        rooms = [];
        filters.search.request = [];
        global = {
          upload = {
            slots = 30;
            speed_limit = 4096;
          };
          download = {
            slots = 500;
            speed_limit = 32768;
          };
        };
        retention = {
          transfers = {
            upload = {
              succeeded = 2880;
              errored = 2880;
              cancelled = 2880;
            };
            download = {
              succeeded = 2880;
              errored = 2880;
              cancelled = 2880;
            };
          };
          files = {
            complete = 20160;
            incomplete = 1440;
          };
        };
        directories = {
          downloads = downloadsDir;
          incomplete = incompleteDir;
        };
        shares = {
          directories = [musicDir];
          filters = [
            "\\.DS_Store$"
            "Thumbs.db$"
            "\\.ini$"
            # Aurral's temporary flow tracks and its M3U files with
            # absolute paths. Only the Library itself is worth sharing.
            "/_(flows|playlists)/"
          ];
          # Without a retention interval slskd only indexes shares at
          # startup. Music imports into this tree continuously, so
          # the index would otherwise go stale and advertise less than we
          # hold. Soulseek peers can withhold search results from users who
          # share nothing, which silently breaks acquisition.
          cache.retention = 360;
        };
        soulseek = {
          listen_port = listenPort;
          picture = profilePicture;
          description = "new to soulseek. sharing what I have. if something does not work/is locked let me know.";
        };
        web = {
          port = webPort;
          url_base = "/slskd";
          https.disabled = true;
          # App-native login is provisioned from the shared admin password;
          # the vhost on the admin domain is LAN/tailnet-only.
          authentication.disabled = false;
        };
        logger.disk = false;
      };
    };

    sops = {
      secrets = {
        slskd_env = {
          owner = "slskd";
          group = "slskd";
          mode = "0400";
          # EnvironmentFile is read once at start, so a rotated secret would
          # otherwise stay unused until an unrelated restart.
          restartUnits = ["slskd.service"];
        };
        slskd_api_key = {};
      };
      templates."slskd-api.env" = {
        content = ''
          SLSKD_API_KEY=${config.sops.placeholder.slskd_api_key}
        '';
        owner = "slskd";
        group = "slskd";
        mode = "0400";
        restartUnits = ["slskd.service"];
      };
    };

    systemd.tmpfiles.rules = [
      "z ${profilePicture} 0644 slskd slskd -"
    ];

    # Since .NET 10.0.13, named mutexes are per-user and their backing files
    # live in $XDG_RUNTIME_DIR, else in the passwd home (/var/empty for this
    # user, read-only). slskd takes a singleton mutex at startup and exits 0
    # when it can't, so give it a private runtime dir.
    # https://github.com/dotnet/runtime/issues/135726
    systemd.services.slskd = {
      environment = {
        XDG_RUNTIME_DIR = "/run/slskd";
        # Workstation GC avoids 12 per-core Server GC heaps on this 16 GiB host.
        DOTNET_gcServer = "0";
        DOTNET_GCConserveMemory = "9";
      };
      serviceConfig = {
        EnvironmentFile = lib.mkAfter [config.sops.templates."slskd-api.env".path];
        RuntimeDirectory = "slskd";
        RuntimeDirectoryMode = "0700";
        SupplementaryGroups = [mediaShare.group];
        UMask = lib.mkForce mediaShare.umask;
      };
    };

    systemd.services.slskd-clean-empty-directories = {
      description = "Remove old empty Soulseek download directories";
      after = ["slskd.service"];
      inherit (config.modules.notify) onFailure;
      unitConfig.RequiresMountsFor = [downloadsDir incompleteDir];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe cleanEmptyDirs;
        User = "slskd";
        Group = "slskd";
        SupplementaryGroups = [mediaShare.group];
        Nice = 19;
        IOSchedulingClass = "idle";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        ReadWritePaths = [downloadsDir incompleteDir];
      };
    };

    systemd.timers.slskd-clean-empty-directories = {
      description = "Clean old empty Soulseek folders daily";
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = "daily";
        Persistent = true;
      };
    };

    services.homelab.caddy.virtualHosts."slskd" = {
      inherit domain;
      pathPrefix = "/slskd";
      reverseProxy = "127.0.0.1:${toString webPort}";
      extraConfig = ''
        # slskd's packaged index keeps the same size and timestamp across
        # some upgrades, so Kestrel can reuse its metadata-based ETag even
        # when the hashed JS and CSS asset names changed. Force the index to
        # refresh or browsers keep stale HTML that points at removed assets.
        @slskd_index path /slskd/
        request_header @slskd_index -If-None-Match
        request_header @slskd_index -If-Modified-Since
        header @slskd_index {
          Cache-Control "no-store"
          -ETag
          -Last-Modified
        }
      '';
    };
  };
}
