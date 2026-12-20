{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  domain = "accounts.${config.services.homelab.domains.zekurio}";
  listen = "127.0.0.1:8091";
  psql = "${config.services.postgresql.package}/bin/psql";
in {
  imports = [inputs.bridgerr.nixosModules.default];

  options.services.homelab.bridgerr.enable = lib.mkEnableOption "Bridgerr account portal for Invidious";

  config = lib.mkIf config.services.homelab.bridgerr.enable {
    services.homelab.caddy.virtualHosts.bridgerr = {
      inherit domain;
      reverseProxy = listen;
    };

    sops.secrets.bridgerr_scim_token.restartUnits = ["bridgerr.service"];

    services.bridgerr = {
      enable = true;
      validateConnections = true;
      credentials.scim-token = config.sops.secrets.bridgerr_scim_token.path;
      settings = {
        server = {
          inherit listen;
          base_url = "https://${domain}";
        };
        oidc = {
          name = "Pocket ID";
          issuer = config.services.homelab.pocket-id.issuerUrl;
          client_id = "bridgerr";
        };
        scim = {
          enabled = true;
          token.credential = "scim-token";
        };
        admin_groups = ["bridgerr_admins"];
        connections.invidious = {
          type = "postgres";
          # Peer authentication uses the unit's system user. The DSN has no password.
          dsn.file = "${pkgs.writeText "invidious-dsn" "postgres://bridgerr@/invidious?host=/run/postgresql"}";
          max_conns = 2;
        };
      };

      services.invidious = {
        name = "Invidious";
        url = "https://${config.services.invidious.domain}";
        script = "${inputs.bridgerr}/examples/invidious/invidious.js";
        connections.db = "invidious";
        access.groups = ["invidious"];
        provision = "manual";
        on_revoke = "suspend";
        settings.api_token = "session";
      };
    };

    services.postgresql.ensureUsers = [{name = "bridgerr";}];

    # Invidious creates its tables on first start. Wait for them here so a
    # failed grant only blocks Bridgerr, including on an empty database.
    systemd.services.bridgerr-invidious-grants = {
      description = "Grant Bridgerr access to Invidious accounts";
      after = ["postgresql.target" "invidious.service"];
      requires = ["postgresql.target"];
      wants = ["invidious.service"];
      serviceConfig = {
        Type = "oneshot";
        User = "postgres";
        RemainAfterExit = true;
        TimeoutStartSec = "1min";
      };
      script = ''
        until ${psql} -X -d invidious -Atc "SELECT to_regclass('public.users') IS NOT NULL" | grep -qx t; do
          sleep 1
        done
        ${psql} -X -v ON_ERROR_STOP=1 -1 -d invidious -f ${./grants.sql}
      '';
    };

    systemd.services.bridgerr = {
      requires = ["bridgerr-invidious-grants.service"];
      after = ["bridgerr-invidious-grants.service"];
    };
  };
}
