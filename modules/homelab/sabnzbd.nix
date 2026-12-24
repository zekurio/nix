{
  config,
  lib,
  ...
}: let
  cfg = config.services.homelab.sabnzbd;
  domain = config.services.homelab.domains.admin;
  port = 6789;
  inherit (config.services.homelab) mediaShare;
  inherit (mediaShare) downloadsRoot;
  mkCategory = name: {
    inherit name;
    dir = "${downloadsRoot}/complete/${name}";
    pp = 3;
    priority = 0;
    newzbin = "";
    script = "None";
  };
in {
  options.services.homelab.sabnzbd = {
    enable = lib.mkEnableOption "SABnzbd Usenet downloader with Caddy integration";
    baseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString port}/sabnzbd";
      description = "URL other services use to reach the SABnzbd API.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.sabnzbd = {
      enable = true;
      configFile = null;
      allowConfigWrite = true;
      settings = {
        misc = {
          host = "127.0.0.1";
          inherit port;
          bandwidth_max = "70M";
          bandwidth_perc = 100;
          # Cap the in-memory article cache so fast Usenet bursts do not push
          # other services into swap on this 16 GiB host.
          cache_limit = "256M";
          # The Arr clients remove completed entries after a successful import.
          history_retention_option = "all";
          username = config.services.homelab.adminUsername;
          password = "@admin_password@";
          api_key = "@sabnzbd_api_key@";
          html_login = true;
          inet_exposure = "api+web (auth needed)";
          # Served under a path prefix on the shared admin domain; url_base
          # prefixes every route including the API.
          url_base = "/sabnzbd";
          # DNS-rebinding protection: Caddy passes the original Host header
          # through, so whitelist the vhost name (direct IP access always
          # passes the check).
          host_whitelist = domain;
          complete_dir = "${downloadsRoot}/complete";
          download_dir = "${downloadsRoot}/incomplete";
          dirscan_dir = "/var/lib/sabnzbd/nzb";
        };

        categories = lib.genAttrs ["radarr" "sonarr" "manual"] mkCategory;
      };
      secretValues = {
        "@admin_password@" = config.sops.secrets.admin_password.path;
        "@sabnzbd_api_key@" = config.sops.secrets.sabnzbd_api_key.path;
      };
    };

    services.homelab.adminPasswordUnits = ["sabnzbd.service"];
    sops.secrets.sabnzbd_api_key = {
      owner = config.services.sabnzbd.user;
      group = config.services.sabnzbd.group;
      mode = "0400";
      restartUnits = ["sabnzbd.service"];
    };

    systemd.services.sabnzbd.serviceConfig = {
      SupplementaryGroups = [
        mediaShare.group
        config.sops.secrets.admin_password.group
      ];
      UMask = lib.mkForce mediaShare.umask;
      # Downloads yield CPU and disk I/O to live playback, voice, and
      # interactive sessions.
      MemoryHigh = "1G";
      MemoryMax = "1536M";
      Nice = 15;
      IOSchedulingClass = "idle";
      CPUWeight = 20;
      IOWeight = 20;
    };

    services.homelab.caddy.virtualHosts."sabnzbd" = {
      inherit domain;
      pathPrefix = "/sabnzbd";
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
