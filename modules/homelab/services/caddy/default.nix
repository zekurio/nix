{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.caddy;

  acmeEmail = "admin@${config.services.homelab.domains.zekurio}";

  prefixBlock = host: ''
    redir ${host.pathPrefix} ${host.pathPrefix}/
    @prefix_${host.name} path ${host.pathPrefix} ${host.pathPrefix}/*
    reverse_proxy @prefix_${host.name} ${host.reverseProxy} {
      header_up X-Forwarded-Prefix ${host.pathPrefix}
    }
  '';

  # Services sharing a domain merge into one site. Each service's `@blocked`
  # matcher is renamed after the service so merged sites keep them apart.
  sites =
    lib.mapAttrs (_: hosts: {
      reverseProxies =
        map (host: host.reverseProxy)
        (lib.filter (host: host.reverseProxy != null && host.pathPrefix == null) hosts);
      extraConfigs =
        lib.concatMap (host:
          lib.optional (host.extraConfig != "") (builtins.replaceStrings ["@blocked"] ["@blocked_${host.name}"] host.extraConfig)
          ++ lib.optional (host.pathPrefix != null) (prefixBlock host))
        hosts;
      # One public entry makes the whole domain public; a private service
      # sharing the domain must restrict its own paths in extraConfig with
      # a `@blocked` matcher.
      public = lib.any (host: host.public) hosts;
      splitDns = lib.any (host: host.splitDns) hosts;
    })
    (lib.groupBy (host: host.domain)
      (lib.mapAttrsToList (name: host: host // {inherit name;}) cfg.virtualHosts));
in {
  options.services.homelab.caddy = {
    privateRanges = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "10.0.0.0/24"
        "10.0.30.2/32"
        "127.0.0.1"
        "::1"
        # shamshel WireGuard hub peers (keep shamshel itself, 10.1.0.1, out of this list).
        "10.1.0.2/32" # Pixel
        "10.1.0.3/32" # Sachiel
      ];
      description = "Source ranges allowed to access private sites.";
    };

    trustedProxies = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = ''
        Upstream reverse proxies whose X-Forwarded-For headers Caddy trusts for
        client IP logging and backends. Does not grant access to private sites,
        which match on the direct peer via remote_ip.
      '';
    };

    virtualHosts = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            domain = lib.mkOption {
              type = lib.types.str;
              description = "Domain name (can be shared across multiple services)";
            };
            pathPrefix = lib.mkOption {
              type = lib.types.nullOr (lib.types.strMatching "/[^[:space:]]*");
              default = null;
              description = "Optional path prefix on a shared domain (e.g., /sonarr). Proxies matching paths to reverseProxy with X-Forwarded-Prefix.";
            };
            reverseProxy = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "Backend address to proxy to (e.g., 127.0.0.1:8096)";
            };
            extraConfig = lib.mkOption {
              type = lib.types.lines;
              default = "";
              description = "Extra Caddy configuration for this virtual host";
            };
            splitDns = lib.mkEnableOption "a fixed DNS challenge delay for split-horizon DNS";
            public = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = ''
                Serve this domain to the internet. Private by default:
                without this flag only clients in privateRanges can
                access the domain. Other clients get a 404.
              '';
            };
          };
        }
      );
      default = {};
      description = "Virtual host configurations for Caddy";
    };
  };

  config = lib.mkIf (cfg.virtualHosts != {}) {
    assertions =
      (lib.mapAttrsToList (domain: site: {
          assertion = lib.length site.reverseProxies <= 1;
          message = "services.homelab.caddy: more than one service sets a root reverseProxy for ${domain}; set pathPrefix or proxy in extraConfig.";
        })
        sites)
      ++ (lib.mapAttrsToList (name: host: {
          assertion = host.pathPrefix == null || host.reverseProxy != null;
          message = "services.homelab.caddy.virtualHosts.${name}: pathPrefix requires reverseProxy.";
        })
        cfg.virtualHosts);

    services.caddy = {
      enable = true;
      package = pkgs.caddy.withPlugins {
        # v0.2.4 is the first release that accepts Cloudflare's prefixed
        # token format (cfut_...); older builds reject those outright.
        plugins = ["github.com/caddy-dns/cloudflare@v0.2.4"];
        hash = "sha256-rpvV/CHi6aqTqJbMtoSDuOUIENkhOdXwbOiXtOkJEmw=";
      };
      globalConfig = ''
        email ${acmeEmail}
        # CNSA 2.0 minimum for transitional ECC leaf certificates; Go 1.27's
        # TLS 1.3 stack negotiates X25519MLKEM768 for key exchange by default.
        key_type p384
        # Every site's certificate comes from this DNS challenge. A
        # resolvers block nested under acme_dns is silently dropped, so the
        # resolvers need their own option.
        acme_dns cloudflare {env.CLOUDFLARE_API_TOKEN}
        tls_resolvers 1.1.1.1 1.0.0.1
        # Caddy waits forever for request headers by default, which lets
        # slow clients hold connections open on the public sites. Body and
        # write timeouts stay unset for uploads and streams.
        servers {
          ${lib.optionalString (cfg.trustedProxies != []) "trusted_proxies static ${lib.concatStringsSep " " cfg.trustedProxies}"}
          timeouts {
            read_header 30s
          }
        }
      '';
      virtualHosts =
        lib.mapAttrs (domain: site: {
          # Caddy keeps ten rolled 100 MiB files per site for 90 days by
          # default. Two weeks is enough to look into a problem.
          logFormat = ''
            output file ${config.services.caddy.logDir}/access-${domain}.log {
              roll_size 10MiB
              roll_keep 5
              roll_keep_for 14d
            }
          '';
          extraConfig = ''
            # TLS 1.2 has no post-quantum key exchange; drop it so peers
            # cannot be downgraded off TLS 1.3 + X25519MLKEM768.
            tls {
              protocols tls1.3
              ${lib.optionalString site.splitDns ''
              # Local DNS can mask a published TXT record. Give Cloudflare
              # time to propagate it before the CA performs validation.
              dns cloudflare {env.CLOUDFLARE_API_TOKEN}
              propagation_delay 30s
              propagation_timeout -1
            ''}
            }
            header {
              Strict-Transport-Security "max-age=31536000"
              X-Robots-Tag "noindex, nofollow"
              ?X-Content-Type-Options "nosniff"
              ?Referrer-Policy "strict-origin-when-cross-origin"
              -Server
            }
            # Drop common exploit scanner probes at the edge before proxying.
            # Wrap in `handle` so it precedes site-level `handle` catch-alls
            # (such as Fluxer's appProxy) in Caddy's directive order.
            @scanner path /.env /.env.* /.git /.git/* /.aws /.aws/* /wp-admin /wp-admin/* /wp-login.php /wp-includes/* /xmlrpc.php /phpmyadmin /phpmyadmin/* /cgi-bin/* *.php *.asp *.aspx *.jsp
            handle @scanner {
              respond 404
            }
            # Caddy has no global encode, so every site gets it here. Its
            # default matcher compresses only text-like types, leaving media
            # streams alone, and it skips WebSockets and flushes SSE as sent.
            encode zstd gzip
            ${lib.optionalString (!site.public) ''
              @not_local not remote_ip ${lib.concatStringsSep " " cfg.privateRanges}
              respond @not_local 404
            ''}
            ${lib.concatStringsSep "\n" site.extraConfigs}
            ${lib.optionalString (site.reverseProxies != []) "reverse_proxy ${lib.head site.reverseProxies}"}
          '';
        })
        sites;
    };

    systemd.services.caddy = {
      environment.GOMEMLIMIT = "256MiB";
      serviceConfig.EnvironmentFile = [config.sops.secrets.caddy_env.path];
    };

    sops.secrets.caddy_env = {
      owner = "caddy";
      group = "caddy";
      mode = "0400";
      # EnvironmentFile is read once at start, so a rotated Cloudflare
      # token would otherwise stay unused until an unrelated restart.
      restartUnits = ["caddy.service"];
    };

    # Open firewall ports for HTTP/HTTPS (80 exists only for HTTP→HTTPS
    # redirects; UDP 443 is HTTP/3)
    networking.firewall.allowedTCPPorts = [
      80
      443
    ];
    networking.firewall.allowedUDPPorts = [443];
  };
}
