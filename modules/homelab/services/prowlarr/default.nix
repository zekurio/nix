{
  config,
  lib,
  ...
}: let
  domain = config.services.homelab.domains.admin;
  port = 9696;
in {
  options.services.homelab.prowlarr = {
    enable = lib.mkEnableOption "Prowlarr indexer manager with Caddy integration";
    baseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString port}/prowlarr";
      description = "URL other services use to reach the Prowlarr API.";
    };
  };

  config = lib.mkIf config.services.homelab.prowlarr.enable {
    services.prowlarr = {
      enable = true;
      environmentFiles = [config.sops.templates."prowlarr.env".path];
      settings = {
        server.urlBase = "/prowlarr";
        # App-native login is provisioned from the shared admin password;
        # the vhost is LAN/tailnet-only, so no forward auth layer in front.
        auth.method = "Forms";
      };
    };

    # Workstation GC avoids 12 per-core Server GC heaps on this 16 GiB host.
    systemd.services.prowlarr.environment = {
      DOTNET_gcServer = "0";
      DOTNET_GCConserveMemory = "9";
    };

    # Pin the API key to the sops value Aurral provisions against. Prowlarr
    # runs under DynamicUser, so systemd reads the root-owned env file before
    # dropping privileges.
    sops.secrets.prowlarr_api_key = {};
    sops.templates."prowlarr.env" = {
      content = "PROWLARR__AUTH__APIKEY=${config.sops.placeholder.prowlarr_api_key}\n";
      mode = "0400";
      restartUnits = ["prowlarr.service"];
    };

    services.homelab.caddy.virtualHosts."prowlarr" = {
      inherit domain;
      pathPrefix = "/prowlarr";
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
