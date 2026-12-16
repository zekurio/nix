{
  config,
  lib,
  pkgs,
  ...
}: let
  media = config.services.homelab.mediaShare;
  domain = config.services.homelab.domains.admin;
  qb = config.services.qbittorrent;
  port = 18080;
  # Hardlinks cannot cross from the SSD Usenet spool to the media dataset.
  root = "/tank/media/torrents";
  configure = pkgs.writeText "qbittorrent-config.py" ''
    import base64
    import configparser
    import hashlib
    import os
    from pathlib import Path

    password = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "password").read_bytes().rstrip(b"\n")
    salt = os.urandom(16)
    digest = hashlib.pbkdf2_hmac("sha512", password, salt, 100000)
    encoded = ":".join(base64.b64encode(part).decode() for part in (salt, digest))
    # Keep the API key issued to Sonarr and Radarr across restarts.
    path = Path("${qb.profileDir}/qBittorrent/config/qBittorrent.conf")
    settings = configparser.RawConfigParser()
    settings.optionxform = str
    settings.read(path)
    settings.read_dict({
        "LegalNotice": {"Accepted": "true"},
        "Network": {"PortForwardingEnabled": "false"},
        "BitTorrent": {
            r"Session\DefaultSavePath": "${root}",
            r"Session\TempPath": "${root}/incomplete",
            r"Session\TempPathEnabled": "true",
            r"Session\DisableAutoTMMByDefault": "false",
        },
        "WebUI": {
            "Address": "127.0.0.1",
            "ServerDomains": '"127.0.0.1;localhost;${domain}"',
            "Username": "${config.services.homelab.adminUsername}",
            "Password_PBKDF2": f'"@ByteArray({encoded})"',
        },
    })
    tmp = path.with_suffix(".tmp")
    with tmp.open("w") as output:
        os.fchmod(output.fileno(), 0o600)
        settings.write(output, space_around_delimiters=False)
    tmp.replace(path)
  '';
in {
  options.services.homelab.qbittorrent.enable = lib.mkEnableOption "qBittorrent for the shared media library";

  config = lib.mkIf config.services.homelab.qbittorrent.enable {
    services.qbittorrent = {
      enable = true;
      group = media.group;
      webuiPort = port;
      torrentingPort = 53743;
    };

    # The upstream openFirewall option also exposes the Web UI.
    networking.firewall = {
      allowedTCPPorts = [qb.torrentingPort];
      allowedUDPPorts = [qb.torrentingPort];
    };

    systemd.tmpfiles.settings.qbittorrent."${qb.profileDir}".d = {
      mode = "0700";
      inherit (qb) user group;
    };

    systemd.tmpfiles.rules = map (path: "d ${path} 2775 ${media.user} ${media.group} -") [
      root
      "${root}/incomplete"
      "${root}/sonarr"
      "${root}/radarr"
    ];

    sops.secrets.admin_password.restartUnits = ["qbittorrent.service"];
    systemd.services.qbittorrent = {
      after = ["zfs-mount.service"];
      unitConfig.ConditionPathIsMountPoint = "/tank/media";
      serviceConfig = {
        UMask = media.umask;
        LoadCredential = "password:${config.sops.secrets.admin_password.path}";
        ExecStartPre = "${pkgs.python3}/bin/python3 ${configure}";
      };
    };

    services.homelab.caddy.virtualHosts.qbittorrent = {
      inherit domain;
      extraConfig = ''
        redir /qbittorrent /qbittorrent/
        @qbittorrent {
          path /qbittorrent/*
          remote_ip ${lib.concatStringsSep " " config.services.homelab.caddy.privateRanges}
        }
        handle @qbittorrent {
          uri strip_prefix /qbittorrent
          reverse_proxy 127.0.0.1:${toString port}
        }
      '';
    };
  };
}
