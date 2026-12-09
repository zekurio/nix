{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.silo;
  domain = "media.${config.services.homelab.domains.zekurio}";
  port = 8090;
  # Matches the omnibus image's built-in silo account so UID 911 resolves in
  # the container's /etc/passwd without running s6/root init, and host file
  # ownership under /var/lib/silo stays valid once Silo is packaged natively.
  siloUid = 911;
  siloGid = 911;
  stateDir = "/var/lib/silo";
  cacheDir = "/var/cache/silo";
  mediaRoot = "/tank/media";
  renderNode = "/dev/dri/renderD128";
  unit = "${config.virtualisation.oci-containers.backend}-silo.service";

  # Declarative deployment document (SILO_CONFIG_FILE). Installs and configures
  # the official OIDC plugin on startup with the stable callback URL
  # https://<domain>/api/v2/auth/oauth/callback.
  deploymentConfig = pkgs.writeText "silo-deployment.json" (builtins.toJSON {
    apiVersion = 1;
    plugins."silo.auth.oidc" = {
      catalog = "silo";
      config = {
        display_name.value = "Pocket ID";
        connection = {
          issuer_url = config.services.homelab.pocket-id.issuerUrl;
          # Not a secret: the browser sees it in every sign-in redirect.
          client_id = cfg.oidcClientId;
          client_secret.fromFile = "/run/secrets/silo_oidc_client_secret";
        };
      };
      auth_binding = {
        capability_id = "oidc";
        enabled = true;
        auto_provision = true;
        callback = "stable";
      };
    };
  });

  ensureDbExtensions = pkgs.writeShellApplication {
    name = "silo-db-extensions";
    runtimeInputs = [config.services.postgresql.package];
    text = ''
      psql -d silo -v ON_ERROR_STOP=1 <<'SQL'
        CREATE EXTENSION IF NOT EXISTS vector WITH SCHEMA public;
        CREATE EXTENSION IF NOT EXISTS pg_trgm;
        CREATE EXTENSION IF NOT EXISTS citext;
        CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
      SQL
    '';
  };
in {
  options.services.homelab.silo = {
    enable = lib.mkEnableOption "Silo media server with Caddy and Pocket ID integration";

    image = lib.mkOption {
      type = lib.types.str;
      default = "ghcr.io/silo-server/silo-server:latest";
      description = "Container image to run.";
    };

    oidcClientId = lib.mkOption {
      type = lib.types.str;
      default = "8936c51c-71db-45d0-95e2-4d4f106c3679";
      description = "Pocket ID OIDC client ID for Silo.";
    };
  };

  config = lib.mkIf cfg.enable {
    modules.podman.enable = lib.mkDefault true;

    users.groups.silo.gid = siloGid;
    users.users.silo = {
      isSystemUser = true;
      uid = siloUid;
      group = "silo";
      home = stateDir;
      description = "Silo media server";
      extraGroups = [
        config.services.homelab.mediaShare.group
        "video"
        "render"
      ];
    };

    # Reuse adam's PostgreSQL 18 cluster instead of the omnibus image's bundled
    # instance so the database carries over unchanged to a native NixOS package.
    services.postgresql = {
      enable = true;
      extensions = ps: [ps.pgvector];
      ensureDatabases = ["silo"];
      ensureUsers = [
        {
          name = "silo";
          ensureDBOwnership = true;
          ensureClauses.login = true;
        }
      ];
    };

    # Silo's migrations create vector and pg_stat_statements, which need
    # superuser when absent. Pre-creating them as postgres keeps the silo role
    # unprivileged.
    systemd.services.silo-db-extensions = {
      description = "Ensure PostgreSQL extensions for Silo";
      requires = ["postgresql-setup.service"];
      after = ["postgresql-setup.service"];
      before = [unit];
      inherit (config.modules.notify) onFailure;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "postgres";
        ExecStart = lib.getExe ensureDbExtensions;
      };
    };

    # Dedicated Redis over Unix socket, owned by the silo user so the container
    # reaches it without extra groups or a TCP port. AOF matches Silo's omnibus
    # config so revoked playback sessions do not survive a crash.
    services.redis.servers.silo = {
      enable = true;
      port = 0;
      user = "silo";
      appendOnly = true;
      settings.maxmemory = "128mb";
    };

    virtualisation.oci-containers.containers.silo = {
      image = cfg.image;
      autoStart = true;
      # Bypass s6-overlay /init: host PostgreSQL and Redis handle the backing
      # services, and running the silo binary directly avoids root processes
      # and omnibus marker files in the state directory.
      entrypoint = "silo";
      user = "${toString siloUid}:${toString siloGid}";
      workdir = stateDir;
      # Host networking lets Silo reach Radarr/Sonarr on loopback with the same
      # URLs a native NixOS package will use, without widening Caddy's
      # privateRanges or opening podman0 firewall ports. adam's firewall keeps
      # 8090/8096/13378 loopback-only.
      networks = ["host"];
      devices = ["${renderNode}:${renderNode}"];
      environment = {
        MODE = "integrated";
        # 8080 is taken on adam's loopback; listen directly on the proxied port.
        PORT = toString port;
        TZ = config.time.timeZone;
        HOME = stateDir;
        PGUSER = "silo";
        DATABASE_URL = "postgres://silo@/silo?host=/run/postgresql&sslmode=disable";
        REDIS_URL = "unix:///run/redis-silo/redis.sock";
        SECRET_KEY_FILE = "/run/secrets/silo_secret_key";
        SILO_CONFIG_FILE = "/etc/silo/deployment.json";
        SILO_PUBLIC_URL = "https://${domain}";
        SILO_PLUGIN_CACHE_DIR = "${stateDir}/plugins";
        SILO_ARTWORK_PATH = "${stateDir}/artwork";
        SILO_TRANSCODE_DIR = "${cacheDir}/transcode";
        SILO_DOWNLOAD_ARTIFACT_DIR = "${cacheDir}/download-artifacts";
        SILO_HW_ACCEL = "auto";
        SILO_HW_DEVICE = renderNode;
        SILO_DB_MAX_CONNECTIONS = "20";
        POSTGRES_TUNE = "off";
        LIBVA_DRIVER_NAME = "iHD";
        GOMEMLIMIT = "1536MiB";
      };
      volumes = [
        # Keep the host media path identical so library records in PostgreSQL
        # stay valid after moving to a native NixOS package.
        "${mediaRoot}:${mediaRoot}:ro"
        "${cacheDir}:${cacheDir}"
        "/run/postgresql:/run/postgresql"
        "/run/redis-silo:/run/redis-silo"
        "${deploymentConfig}:/etc/silo/deployment.json:ro"
        "${config.sops.secrets.silo_secret_key.path}:/run/secrets/silo_secret_key:ro"
        "${config.sops.secrets.silo_oidc_client_secret.path}:/run/secrets/silo_oidc_client_secret:ro"
      ];
      extraOptions = [
        # The omnibus image symlinks /var/lib/silo -> /config/silo, which would
        # make Silo record artwork.storage_identity as local|/config/silo/artwork
        # and refuse /var/lib/silo/artwork once packaged natively. An empty
        # tmpfs over /var/lib hides that symlink before bind-mounting stateDir.
        "--tmpfs=/var/lib:mode=0755,notmpcopyup"
        "--volume=${stateDir}:${stateDir}"
        # Skip the anonymous volume the omnibus image's VOLUME /config declares.
        "--image-volume=ignore"
        "--group-add=${toString config.users.groups.${config.services.homelab.mediaShare.group}.gid}"
        "--group-add=${toString config.ids.gids.render}"
        "--group-add=${toString config.ids.gids.video}"
        "--memory=2g"
        "--memory-reservation=1536m"
        "--stop-timeout=120"
      ];
    };

    # plugins is 0700 to satisfy Silo's private-directory check for the
    # Sigstore TUF trust-root cache.
    systemd.tmpfiles.rules = [
      "d ${stateDir} 0750 silo silo -"
      "d ${stateDir}/artwork 0750 silo silo -"
      "d ${stateDir}/plugins 0700 silo silo -"
      "d ${stateDir}/compat 0750 silo silo -"
      "d ${stateDir}/compat/jellyfin-web 0750 silo silo -"
      "d ${cacheDir} 0750 silo silo -"
      "d ${cacheDir}/transcode 0750 silo silo -"
      "d ${cacheDir}/download-artifacts 0750 silo silo -"
    ];

    systemd.services.${lib.removeSuffix ".service" unit} = {
      requires = [
        "postgresql.service"
        "silo-db-extensions.service"
        "redis-silo.service"
      ];
      after = [
        "postgresql.service"
        "silo-db-extensions.service"
        "redis-silo.service"
        "zfs-mount.service"
      ];
      unitConfig.RequiresMountsFor = [mediaRoot];
      serviceConfig.TimeoutStopSec = lib.mkForce 150;
    };

    sops.secrets =
      lib.genAttrs [
        "silo_secret_key"
        "silo_oidc_client_secret"
      ] (_: {
        owner = "silo";
        group = "silo";
        mode = "0400";
        restartUnits = [unit];
      });

    # Public: native apps and browsers outside the tailnet stream through it.
    services.homelab.caddy.virtualHosts.silo = {
      inherit domain;
      public = true;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
