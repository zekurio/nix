{
  config,
  lib,
  ...
}: let
  mediaShare = config.services.homelab.mediaShare;
  domain = config.services.homelab.domains.admin;
  port = 7878;
in {
  options.services.homelab.radarr = {
    enable = lib.mkEnableOption "Radarr movie manager with Caddy integration";
    baseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString port}/radarr";
      description = "URL other services use to reach the Radarr API.";
    };
  };

  config = lib.mkIf config.services.homelab.radarr.enable {
    services.radarr = {
      enable = true;
      settings = {
        server.urlBase = "/radarr";
        # App-native login is provisioned from the shared admin password;
        # the vhost is LAN/WireGuard-only, so no forward auth layer in front.
        auth.method = "Forms";
      };
    };

    systemd.services.radarr = {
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
    # Without it Radarr uses the key it generated into config.xml.
    services.radarr.environmentFiles = [config.sops.templates."radarr.env".path];
    sops.secrets.radarr_api_key = {};
    sops.templates."radarr.env" = {
      content = "RADARR__AUTH__APIKEY=${config.sops.placeholder.radarr_api_key}\n";
      owner = config.services.radarr.user;
      group = config.services.radarr.group;
      mode = "0400";
      restartUnits = ["radarr.service"];
    };

    services.homelab.caddy.virtualHosts."radarr" = {
      inherit domain;
      pathPrefix = "/radarr";
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
