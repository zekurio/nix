# Sonarr, Radarr and Prowlarr are the same application underneath and differ
# only in the values below.
{
  config,
  lib,
  pkgs,
  ...
}: let
  homelab = config.services.homelab;
  inherit (homelab) mediaShare;

  # Pocket ID subject identifier (sub) for the admin account.
  oidcUserIdentifier = "0ddcdd82-e0f2-4fe5-bbed-1c7b0d60e397";

  apps = {
    prowlarr = {
      description = "Prowlarr indexer manager";
      port = 9696;
      memoryHigh = "256M";
      memoryMax = "384M";
      # Runs as a dynamic user and never touches the media tree.
      managesMedia = false;
      oidcClientId = null;
    };
    radarr = {
      description = "Radarr movie manager";
      port = 7878;
      memoryHigh = "384M";
      memoryMax = "640M";
      managesMedia = true;
      # Not a secret: the browser sees it in every sign-in redirect.
      oidcClientId = "2e8ca0ae-fa28-4360-bc75-33a7e565726d";
    };
    sonarr = {
      description = "Sonarr TV show manager";
      port = 8989;
      memoryHigh = "384M";
      memoryMax = "640M";
      managesMedia = true;
      # Not a secret: the browser sees it in every sign-in redirect.
      oidcClientId = "55875ec1-140e-4d49-b04c-905a611ba16a";
    };
  };

  provisionAuth =
    pkgs.writers.writeGuileBin "servarr-provision-admin-auth" {
      libraries = [
        pkgs.guile-gcrypt
        pkgs.guile-sqlite3
      ];
    } ''
      ${builtins.readFile ./servarr_auth.scm}
      (main (command-line))
    '';

  mkApp = name: app: let
    service = config.services.${name};
    adminPassword = config.sops.secrets.admin_password;
    useOidc = app.oidcClientId != null;
    upperName = lib.toUpper name;
  in
    lib.mkIf homelab.${name}.enable (lib.mkMerge [
      {
        services.${name} = {
          enable = true;
          environmentFiles = [config.sops.templates."${name}.env".path];
          settings.server.urlBase = "/${name}";
        };

        systemd.services.${name} = {
          # Workstation GC avoids 12 per-core Server GC heaps on this 16 GiB host.
          environment = {
            DOTNET_gcServer = "0";
            DOTNET_GCConserveMemory = "9";
          };
          serviceConfig = {
            MemoryHigh = app.memoryHigh;
            MemoryMax = app.memoryMax;
            Nice = 5;
            IOWeight = 50;
          };
        };

        # Pin the API key to the sops value the other services read. Without
        # it the app uses the key it generated into config.xml.
        sops.secrets."${name}_api_key" = {};
        sops.templates."${name}.env" = {
          content =
            "${upperName}__AUTH__APIKEY=${config.sops.placeholder."${name}_api_key"}\n"
            + lib.optionalString useOidc "${upperName}__AUTH__OIDCCLIENTSECRET=${config.sops.placeholder."${name}_oidc_client_secret"}\n";
          mode = "0400";
          restartUnits = ["${name}.service"];
        };

        services.homelab.caddy.virtualHosts.${name} = {
          domain = homelab.domains.admin;
          pathPrefix = "/${name}";
          reverseProxy = "127.0.0.1:${toString app.port}";
        };
      }

      (lib.mkIf useOidc {
        services.${name}.settings.auth = {
          method = "Oidc";
          required = "Enabled";
          oidcAuthority = homelab.pocket-id.issuerUrl;
          inherit (app) oidcClientId;
          oidcScopes = "openid email profile";
          inherit oidcUserIdentifier;
        };
        sops.secrets."${name}_oidc_client_secret" = {};
      })

      (lib.mkIf (!useOidc) {
        services.${name}.settings.auth.method = "Forms";
        services.homelab.adminPasswordUnits = ["${name}.service"];
        systemd.services.${name} = {
          postStart = lib.mkAfter ''
            ${lib.getExe provisionAuth} ${lib.escapeShellArgs ["${service.dataDir}/${name}.db" adminPassword.path homelab.adminUsername]}
          '';
          serviceConfig.SupplementaryGroups = [adminPassword.group];
        };
      })

      (lib.mkIf app.managesMedia {
        sops.templates."${name}.env" = {
          owner = service.user;
          group = service.group;
        };
        systemd.services.${name} = {
          unitConfig.RequiresMountsFor = [mediaShare.downloadsRoot];
          serviceConfig = {
            SupplementaryGroups = [mediaShare.group];
            UMask = lib.mkForce mediaShare.umask;
          };
        };
      })
    ]);
in {
  options.services.homelab =
    lib.mapAttrs (name: app: {
      enable = lib.mkEnableOption "${app.description} with Caddy integration";
      baseUrl = lib.mkOption {
        type = lib.types.str;
        default = "http://127.0.0.1:${toString app.port}/${name}";
        description = "URL other services use to reach the API.";
      };
    })
    apps;

  config = lib.mkMerge (lib.mapAttrsToList mkApp apps);
}
