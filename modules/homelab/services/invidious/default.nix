{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.invidious;
  domain = "yt.${config.services.homelab.domains.zekurio}";
  port = 3000;
  companionPort = 8282;
  companionKeyDir = "/var/lib/invidious-companion-key";

  companionDate = let
    d = inputs.invidious-companion.lastModifiedDate;
  in "${builtins.substring 0 4 d}.${builtins.substring 4 2 d}.${builtins.substring 6 2 d}";
  companionCommit = inputs.invidious-companion.shortRev or "unknown";

  ensureCompanionKey = pkgs.writeShellApplication {
    name = "invidious-companion-key";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.pwgen
    ];
    text = ''
      umask 077
      key_file="${companionKeyDir}/key"
      if [ ! -s "$key_file" ]; then
        # invidious-companion validates SERVER_SECRET_KEY as strictly 16 ASCII
        # alphanumerics (/^[a-zA-Z0-9]{16}$/).
        pwgen -s 16 1 | tr -d '\n' > "$key_file"
      fi
      key="$(< "$key_file")"
      jq -n --arg key "$key" '{invidious_companion_key: $key}' > "${companionKeyDir}/invidious.json"
      printf 'SERVER_SECRET_KEY=%s\n' "$key" > "${companionKeyDir}/companion.env"
    '';
  };

  startCompanion = pkgs.writeShellApplication {
    name = "invidious-companion";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.deno
    ];
    text = ''
      # DynamicUser makes /var/cache/invidious-companion a symlink into
      # /var/cache/private, which Deno.openKv rejects. Resolve it first.
      cache_dir="$(readlink -f "$CACHE_DIRECTORY")"
      export CACHE_DIRECTORY="$cache_dir"
      export DENO_DIR="$cache_dir/deno"
      cd ${lib.escapeShellArg inputs.invidious-companion}
      exec deno run \
        --frozen \
        --allow-import=github.com:443,jsr.io:443,cdn.jsdelivr.net:443,esm.sh:443,deno.land:443 \
        --allow-net \
        --allow-env \
        --allow-sys=hostname \
        --allow-read=".,$cache_dir" \
        --allow-write="$cache_dir" \
        src/main.ts \
        --_version_date=${lib.escapeShellArg companionDate} \
        --_version_commit=${lib.escapeShellArg companionCommit}
    '';
  };
in {
  options.services.homelab.invidious = {
    enable = lib.mkEnableOption "Invidious YouTube front-end with companion and Caddy integration";
    registrationEnabled = lib.mkEnableOption "new Invidious account signups";
  };

  config = lib.mkIf cfg.enable {
    services.invidious = {
      enable = true;
      inherit domain port;
      # Without nginx.enable the upstream module binds 0.0.0.0; keep it behind Caddy.
      address = "127.0.0.1";
      database.createLocally = true;
      extraSettingsFile = "/run/credentials/invidious.service/companion-config";
      settings = {
        https_only = true;
        external_port = 443;
        invidious_companion = [
          {
            private_url = "http://127.0.0.1:${toString companionPort}/companion";
            public_url = "https://${domain}/companion";
          }
        ];
        statistics_enabled = false;
        registration_enabled = cfg.registrationEnabled;
        admins = ["zekurio"];
        # Timedtext captions get rate-limited from server IPs; InnerTube avoids that.
        use_innertube_for_captions = true;
        # Keep /api/v1/videos and friends enabled for third-party clients.
        disable_abusable_api = false;
      };
    };

    systemd.services.invidious-companion-key = {
      description = "Generate shared secret key for Invidious and its companion";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = "invidious-companion-key";
        StateDirectoryMode = "0700";
        ExecStart = lib.getExe ensureCompanionKey;
      };
    };

    systemd.services.invidious-companion = {
      description = "Invidious companion (YouTube stream and PO token helper)";
      wantedBy = ["multi-user.target"];
      wants = ["network-online.target"];
      requires = ["invidious-companion-key.service"];
      after = [
        "network-online.target"
        "invidious-companion-key.service"
      ];
      environment = {
        HOST = "127.0.0.1";
        PORT = toString companionPort;
        SERVER_BASE_PATH = "/companion";
      };
      serviceConfig = {
        ExecStart = lib.getExe startCompanion;
        EnvironmentFile = ["${companionKeyDir}/companion.env"];
        Restart = "always";
        RestartSec = "2s";
        DynamicUser = true;
        CacheDirectory = "invidious-companion";
        CacheDirectoryMode = "0750";
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateTmp = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProtectSystem = "strict";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        CapabilityBoundingSet = "";
        UMask = "0077";
      };
    };

    # Use wants rather than requires for the companion so Invidious's hourly
    # restart leaves the companion's warm PO token session alone.
    systemd.services.invidious = {
      requires = ["invidious-companion-key.service"];
      wants = ["invidious-companion.service"];
      after = [
        "invidious-companion-key.service"
        "invidious-companion.service"
      ];
      serviceConfig.LoadCredential = [
        "companion-config:${companionKeyDir}/invidious.json"
      ];
    };

    # Public: proxied via shamshel so web and third-party clients work away from home.
    services.homelab.caddy.virtualHosts.invidious = {
      inherit domain;
      public = true;
      extraConfig = ''
        reverse_proxy /companion/* 127.0.0.1:${toString companionPort}
      '';
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
