{
  config,
  lib,
  ...
}: let
  mediaShare = config.services.homelab.mediaShare;
  domain = config.services.homelab.domains.admin;
  port = 8989;
in {
  options.services.homelab.sonarr = {
    enable = lib.mkEnableOption "Sonarr TV show manager with Caddy integration";
    baseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString port}/sonarr";
      description = "URL other services use to reach the Sonarr API.";
    };
  };

  config = lib.mkIf config.services.homelab.sonarr.enable {
    services.sonarr = {
      enable = true;
      settings = {
        server.urlBase = "/sonarr";
        # App-native login is provisioned from the shared admin password;
        # the vhost is LAN/WireGuard-only, so no forward auth layer in front.
        auth.method = "Forms";
      };
    };

    systemd.services.sonarr = {
      unitConfig.RequiresMountsFor = [mediaShare.downloadsRoot];
      # Workstation GC avoids 12 per-core Server GC heaps on this 16 GiB host.
      environment = {
        DOTNET_gcServer = "0";
        DOTNET_GCConserveMemory = "9";
      };
      serviceConfig = {
        SupplementaryGroups = [mediaShare.group];
        UMask = lib.mkForce mediaShare.umask;
      };
    };

    # Pin the API key to the sops value Configarr, Blitzcrank and media-cleanup read.
    # Without it Sonarr uses the key it generated into config.xml.
    services.sonarr.environmentFiles = [config.sops.templates."sonarr.env".path];
    sops.secrets.sonarr_api_key = {};
    sops.templates."sonarr.env" = {
      content = "SONARR__AUTH__APIKEY=${config.sops.placeholder.sonarr_api_key}\n";
      owner = config.services.sonarr.user;
      group = config.services.sonarr.group;
      mode = "0400";
      restartUnits = ["sonarr.service"];
    };

    services.homelab.caddy.virtualHosts."sonarr" = {
      inherit domain;
      pathPrefix = "/sonarr";
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
