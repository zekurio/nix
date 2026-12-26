{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.papra;
  domain = "docs.${config.services.homelab.domains.zekurio}";
  port = 1221;
  documents = "/tank/papra";
  # Pocket ID's client for Papra needs
  # https://<domain>/api/auth/oauth2/callback/<providerId> as its callback URL.
  providerId = "pocket-id";

  # Papra runs its migrations through tsx, which resolves #cjs-loader from its
  # own package.json. nixpkgs does not install that file.
  # https://github.com/NixOS/nixpkgs/pull/604914
  tsxFixed = pkgs.tsx.version != "4.23.16" || lib.hasInfix "package.json" pkgs.tsx.installPhase;
  package =
    lib.warnIf tsxFixed
    "modules/homelab/papra.nix: nixpkgs' tsx is now ${pkgs.tsx.version} (override written for 4.23.16) or installs its package.json; drop the tsx override."
    (pkgs.papra.override {
      tsx = pkgs.tsx.overrideAttrs {
        postInstall = "cp package.json $out/lib/tsx/";
      };
    });
in {
  options.services.homelab.papra.enable =
    lib.mkEnableOption "Papra document archive with Caddy integration";

  config = lib.mkIf cfg.enable {
    services.papra = {
      enable = true;
      inherit package;
      environment = {
        PORT = port;
        # Papra binds 0.0.0.0 by default; Caddy is the only way in.
        SERVER_HOSTNAME = "127.0.0.1";
        APP_BASE_URL = "https://${domain}";
        DOCUMENT_STORAGE_FILESYSTEM_ROOT = documents;
        # Pocket ID is the only way to sign in. Registration stays on so an
        # account is created on first OIDC login; who may log in at all is
        # decided by the user groups allowed on Pocket ID's Papra client.
        # The first account becomes Papra's admin.
        AUTH_PROVIDERS_EMAIL_IS_ENABLED = false;
        DOCUMENTS_OCR_LANGUAGES = "deu,eng";
      };
      environmentFiles = [config.sops.templates."papra.env".path];
    };

    # The unit lists the documents directory in ReadWritePaths, so it fails to
    # start until the dataset exists.
    services.homelab.datasets.papra = {
      quota = "20G";
      snapshots = "precious";
      setup = ''
        chown ${config.services.papra.user}:${config.services.papra.group} ${documents}
        chmod 0700 ${documents}
      '';
      requiredBy = ["papra"];
    };

    systemd.services.papra.serviceConfig = {
      # tesseract.js caches downloaded OCR language data in the working
      # directory, which is / and read-only under ProtectSystem=strict.
      WorkingDirectory = "/var/lib/papra";
      # OCR runs tesseract in-process during uploads.
      MemoryHigh = "512M";
      MemoryMax = "1G";
    };

    sops.secrets = {
      papra_auth_secret = {};
      papra_oidc_client_secret = {};
    };
    # systemd strips unescaped double quotes from EnvironmentFile values, so
    # the JSON goes in single quotes, which it keeps verbatim.
    sops.templates."papra.env" = {
      content = ''
        AUTH_SECRET=${config.sops.placeholder.papra_auth_secret}
        AUTH_PROVIDERS_CUSTOMS='${builtins.toJSON [
          {
            inherit providerId;
            providerName = "Pocket ID";
            type = "oidc";
            discoveryUrl = "${config.services.homelab.pocket-id.issuerUrl}/.well-known/openid-configuration";
            # Not a secret: the browser sees it in every sign-in redirect.
            clientId = "c8589bd1-3043-4164-b7cc-2ce95ddf2884";
            clientSecret = config.sops.placeholder.papra_oidc_client_secret;
            scopes = ["openid" "email" "profile"];
            pkce = true;
          }
        ]}'
      '';
      owner = config.services.papra.user;
      group = config.services.papra.group;
      mode = "0400";
      restartUnits = ["papra.service"];
    };

    # Private: documents are only reachable from the LAN and WireGuard.
    services.homelab.caddy.virtualHosts.papra = {
      inherit domain;
      reverseProxy = "127.0.0.1:${toString port}";
    };
  };
}
