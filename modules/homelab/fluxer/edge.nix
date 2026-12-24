{
  config,
  lib,
  ...
}: let
  cfg = config.services.homelab.fluxer;
  fluxer = config.services.fluxer;
  proxy = targets: ''
    reverse_proxy ${lib.concatStringsSep " " (lib.toList targets)} {
      lb_try_duration 5s
      # Caddy trusts no upstream proxy, so client_ip is always the direct peer.
      header_up X-Forwarded-For {client_ip}
      header_up X-Real-IP {client_ip}
      header_up -Forwarded
    }
  '';
in {
  config = lib.mkIf cfg.enable {
    # Keep fluxer-nix's own edge off so it does not inject global
    # trusted_proxies into Caddy's servers block; inline the routes directly
    # on the homelab vhost instead of double-proxying through a Unix socket.
    # Keep these routes in step with fluxer-nix's modules/edge.nix.
    services.fluxer.edge.enable = false;
    # fluxer-nix turns voice on only with its own edge serving /livekit, and
    # binds LiveKit's signalling port on all interfaces when edge is off.
    services.fluxer.livekit = {
      url = "${fluxer.publicOrigin}/livekit";
      bindAddresses = lib.mkDefault ["127.0.0.1"];
    };

    services.homelab.caddy.virtualHosts.fluxer = {
      domain = fluxer.domain;
      public = true;
      extraConfig = ''
        handle /_health {
          respond "OK" 200
        }

        handle_path /api/* {
          ${proxy fluxer.endpoints.api}
        }

        handle /gateway {
          rewrite * /
          ${proxy fluxer.endpoints.gateway}
        }

        handle_path /gateway/* {
          ${proxy fluxer.endpoints.gateway}
        }

        handle_path /media/* {
          ${proxy fluxer.endpoints.mediaProxy}
        }

        handle_path /livekit/* {
          ${proxy fluxer.endpoints.livekit}
        }

        handle ${fluxer.admin.basePath} {
          rewrite * /
          ${proxy fluxer.endpoints.admin}
        }

        handle_path ${fluxer.admin.basePath}/* {
          ${proxy fluxer.endpoints.admin}
        }

        @staticAssets path /web/* /emoji/* /libs/* /avatars/* /badges/* /desktop/*
        handle @staticAssets {
          root * ${fluxer.edge.staticPackage}
          header {
            X-Content-Type-Options nosniff
            Referrer-Policy strict-origin-when-cross-origin
            X-Frame-Options DENY
            Permissions-Policy "accelerometer=(), camera=(), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), payment=(), usb=()"
            Access-Control-Allow-Origin *
            Cache-Control "public, max-age=3600, must-revalidate"
            -Server
          }
          @hashedBadges path_regexp ^/badges/[0-9a-f]{16}\.(webp|png)$
          header @hashedBadges {
            defer
            Cache-Control "public, max-age=31536000, immutable"
          }
          file_server
        }

        handle /.well-known/fluxer {
          ${proxy fluxer.endpoints.api}
        }

        handle /.well-known/webfinger {
          ${proxy fluxer.endpoints.api}
        }

        handle {
          ${proxy fluxer.endpoints.appProxy}
        }
      '';
    };
  };
}
