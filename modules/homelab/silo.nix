{
  config,
  inputs,
  lib,
  ...
}: let
  cfg = config.services.homelab.silo;
  domain = "media.${config.services.homelab.domains.zekurio}";
  # 8080 is taken on adam's loopback; listen directly on the proxied port.
  port = 8090;
in {
  imports = [
    inputs.silo-nix.nixosModules.default
  ];

  options.services.homelab.silo = {
    enable = lib.mkEnableOption "Silo media server with Caddy and Pocket ID integration";

    baseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString port}";
      description = "URL other services use to reach the Silo API.";
    };

    publicUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://${domain}";
      readOnly = true;
      description = "Public origin of Silo for user-facing links.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.silo = {
      enable = true;
      inherit port;
      mediaDirs = ["/tank/media"];
      secretKeyFile = config.sops.secrets.silo_secret_key.path;
      credentials.oidc-client-secret = config.sops.secrets.silo_oidc_client_secret.path;

      environment = {
        SILO_PUBLIC_URL = cfg.publicUrl;
        SILO_HW_ACCEL = "auto";
        SILO_HW_DEVICE = "/dev/dri/renderD128";
        SILO_DB_MAX_CONNECTIONS = "20";
        SILO_BACKUP_TIME = "08:10";
        # Behind local Caddy, socket send-buffer tuning is unnecessary and
        # only logs a warning without CAP_NET_ADMIN.
        SILO_NET_TCP_SEND_BUFFER = "off";
        LIBVA_DRIVER_NAME = "iHD";
        GOMEMLIMIT = "1536MiB";
      };

      # Declarative deployment document (SILO_CONFIG_FILE). Installs and
      # configures the official OIDC plugin on startup with the stable callback
      # URL https://<domain>/api/v2/auth/oauth/callback.
      settings = {
        apiVersion = 1;
        plugins."silo.auth.oidc" = {
          catalog = "silo";
          config = {
            display_name.value = "Pocket ID";
            connection = {
              issuer_url = config.services.homelab.pocket-id.issuerUrl;
              # Not a secret: the browser sees it in every sign-in redirect.
              client_id = "8936c51c-71db-45d0-95e2-4d4f106c3679";
              client_secret.fromFile = "/run/credentials/silo.service/oidc-client-secret";
              request_groups_scope = true;
            };
            access.admin_groups = "admins";
          };
          auth_binding = {
            capability_id = "oidc";
            enabled = true;
            auto_provision = true;
            callback = "stable";
          };
        };
      };
    };

    # Read access to /tank/media; silo-nix already adds render, video, and the
    # Redis group to the unit's SupplementaryGroups.
    users.users.silo.extraGroups = [
      config.services.homelab.mediaShare.group
    ];

    # Keep the existing user so /var/lib/redis-silo AOF files stay writable
    # across the container-to-native switch.
    services.redis.servers.silo = {
      user = "silo";
      settings.maxmemory = "128mb";
    };

    # /tank/media is a ZFS dataset mounted by zfs-mount.service rather than a
    # systemd .mount unit, so RequiresMountsFor alone does not wait for it.
    systemd.services.silo = {
      after = ["zfs-mount.service"];
      serviceConfig = {
        MemoryHigh = "1536M";
        MemoryMax = "2G";
      };
    };
    systemd.services.redis-silo.serviceConfig = {
      MemoryHigh = "192M";
      MemoryMax = "256M";
    };

    # The unit reads both through LoadCredential, so they stay root-only.
    sops.secrets = {
      silo_secret_key.restartUnits = ["silo.service"];
      silo_oidc_client_secret.restartUnits = ["silo.service"];
    };

    # Public: native apps and browsers outside the home network stream through it.
    services.homelab.caddy.virtualHosts.silo = {
      inherit domain;
      public = true;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
