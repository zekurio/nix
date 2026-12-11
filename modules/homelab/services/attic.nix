{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.attic;
  domain = "cache.${config.services.homelab.domains.zekurio}";
  listen = "127.0.0.1:8089";
in {
  options.services.homelab.attic.enable = lib.mkEnableOption "Attic binary cache";

  config = lib.mkIf cfg.enable {
    sops.secrets.attic_env.restartUnits = ["atticd.service"];

    # A stable UID owns the ZFS storage and authenticates over the PostgreSQL socket.
    users.groups.atticd = {};
    users.users.atticd = {
      isSystemUser = true;
      group = "atticd";
    };
    services.postgresql = {
      ensureDatabases = ["atticd"];
      ensureUsers = [
        {
          name = "atticd";
          ensureDBOwnership = true;
        }
      ];
    };
    services.atticd = {
      enable = true;
      environmentFile = config.sops.secrets.attic_env.path;
      settings = {
        inherit listen;
        api-endpoint = "https://${domain}/";
        database.url = "postgresql://atticd@localhost/atticd?host=/run/postgresql";
        storage = {
          type = "local";
          path = "/tank/attic";
        };
        garbage-collection = {
          interval = "12 hours";
          default-retention-period = "30 days";
        };
      };
    };
    systemd.services.atticd = {
      requires = ["tank-datasets.service"];
      after = ["tank-datasets.service"];
      serviceConfig.ExecStartPre = "${pkgs.util-linux}/bin/mountpoint -q /tank/attic";
    };
    environment.systemPackages = [pkgs.attic-client];

    # GitHub-hosted builders need public reads. Attic authenticates uploads.
    services.homelab.caddy.virtualHosts.attic = {
      inherit domain;
      public = true;
      splitDns = true;
      reverseProxy = listen;
    };
  };
}
