{
  config,
  lib,
  ...
}: let
  domain = "auth.${config.services.homelab.domains.zekurio}";
  port = 1411;
in {
  options.services.homelab.pocket-id = {
    enable = lib.mkEnableOption "Pocket ID authentication server with Caddy integration";
    issuerUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://${domain}";
      readOnly = true;
      description = "OIDC issuer URL for Pocket ID.";
    };
  };

  config = lib.mkIf config.services.homelab.pocket-id.enable {
    services.pocket-id = {
      enable = true;
      settings = {
        APP_URL = config.services.homelab.pocket-id.issuerUrl;
        TRUST_PROXY = true;
        PORT = port;
        HOST = "127.0.0.1";
      };
      environmentFile = config.sops.secrets.pocket_id_env.path;
    };

    systemd.services.pocket-id = {
      environment.GOMEMLIMIT = "128MiB";
      # Sign-in stays protected from OOM kills.
      serviceConfig = {
        OOMScoreAdjust = -200;
        MemoryMax = "256M";
      };
    };

    sops.secrets.pocket_id_env = {
      owner = config.services.pocket-id.user;
      group = config.services.pocket-id.group;
      mode = "0400";
      # EnvironmentFile is read once at start, so a rotated secret would
      # otherwise stay unused until an unrelated restart.
      restartUnits = ["pocket-id.service"];
    };

    # Public: external OIDC clients (Immich mobile sync, Fluxer login)
    # need discovery, authorization and callback reachability.
    services.homelab.caddy.virtualHosts."pocket-id" = {
      inherit domain;
      public = true;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
