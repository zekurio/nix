{
  config,
  lib,
  ...
}: let
  zekurio = config.services.homelab.domains.zekurio;

  # Public services hosted on adam, proxied over the WireGuard tunnel so adam's
  # home IP stays out of public DNS and Flint needs no inbound 80/443 forwards.
  # Private services (t3, admin, docs, cc, sync) are deliberately omitted here
  # and remain reachable only over LAN or WireGuard directly to adam.
  adamPublicHosts = {
    adam-pocket-id = "auth.${zekurio}";
    adam-immich = "photos.${zekurio}";
    adam-silo = "media.${zekurio}";
    adam-funkbild = "clips.${zekurio}";
    adam-orianna = "ori.${zekurio}";
  };

  mkAdamProxy = name: domain: {
    inherit domain;
    public = true;
    # Android TV 9 lacks native TLS 1.3 support. Keep the upstream on TLS 1.3.
    allowTLS12 = name == "adam-silo";
    extraConfig = ''
      reverse_proxy https://10.1.0.4:443 {
        header_up Host {host}
        header_up X-Forwarded-For {client_ip}
        header_up X-Real-IP {client_ip}
        header_up -Forwarded
        transport http {
          tls_server_name ${domain}
        }
      }
    '';
  };
in {
  services.homelab.caddy.virtualHosts = lib.mapAttrs mkAdamProxy adamPublicHosts;
}
