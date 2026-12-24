{
  config,
  inputs,
  lib,
  ...
}: let
  cfg = config.services.homelab.blitzcrank-mcp;
  port = 8485;
  inherit (config.services.homelab) mediaShare;
in {
  imports = [
    inputs.blitzcrank.nixosModules.blitzcrank-mcp
  ];

  options.services.homelab.blitzcrank-mcp = {
    enable = lib.mkEnableOption "Blitzcrank MCP server for the media stack";
    url = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString port}/mcp";
      description = "MCP endpoint the Blitzcrank host connects to.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.homelab.silo.enable;
        message = "services.homelab.blitzcrank-mcp requires services.homelab.silo.";
      }
    ];

    services.blitzcrank-mcp = {
      enable = true;
      inherit port;

      # Directories the media tools may inspect with ffprobe and ffmpeg, and
      # nothing else. Include SABnzbd's completed tree and the imported
      # libraries. Music and the private tree are deliberately absent: the
      # agent never handles them.
      mediaRoots = [
        mediaShare.downloadsRoot
        "/tank/media/shows"
        "/tank/media/anime"
        "/tank/media/movies"
      ];
      # The unit runs as a dynamic user, which reads the media tree only as
      # a member of the share group.
      supplementaryGroups = [mediaShare.group];
      environmentFile = config.sops.templates."blitzcrank-mcp.env".path;

      # Non-secret configuration; the token and every API key live in the env
      # template. A service is served only when both its URL and key are set.
      settings = {
        SILO_URL = config.services.homelab.silo.baseUrl;
        SILO_PUBLIC_URL = config.services.homelab.silo.publicUrl;
        SONARR_URL = config.services.homelab.sonarr.baseUrl;
        RADARR_URL = config.services.homelab.radarr.baseUrl;
        SABNZBD_URL = config.services.homelab.sabnzbd.baseUrl;
      };
    };

    systemd.services.blitzcrank-mcp = {
      environment.NODE_OPTIONS = "--max-old-space-size=384";
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "768M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    sops.templates."blitzcrank-mcp.env" = {
      content = ''
        BLITZCRANK_MCP_TOKEN=${config.sops.placeholder.blitzcrank_mcp_token}
        SILO_API_KEY=${config.sops.placeholder.silo_api_key}
        SONARR_API_KEY=${config.sops.placeholder.sonarr_api_key}
        RADARR_API_KEY=${config.sops.placeholder.radarr_api_key}
        SABNZBD_API_KEY=${config.sops.placeholder.sabnzbd_api_key}
      '';
      mode = "0400";
      # Rendering a changed template does not touch the unit, so without this
      # a rotated key would sit unread until the next unrelated restart.
      restartUnits = ["blitzcrank-mcp.service"];
    };

    sops.secrets = {
      # The host presents the same token on every request.
      blitzcrank_mcp_token = {};
      # Unscoped account key of a Silo admin account.
      silo_api_key = {};
      sonarr_api_key = {};
      radarr_api_key = {};
      sabnzbd_api_key = {};
    };
  };
}
