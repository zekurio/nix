{
  config,
  lib,
  pkgs,
  ...
}: let
  homelab = config.services.homelab;
  # Tailscale assigns this address to Adam for the lifetime of the node.
  address = "100.77.212.45";
  hosts = lib.attrValues homelab.caddy.virtualHosts;
  public = map (host: host.domain) (lib.filter (host: host.public) hosts);
  private = lib.subtractLists public (lib.unique (map (host: host.domain) hosts));
  names = ["adam.${homelab.domains.zekurio}"] ++ private;
  # A separate instance leaves systemd-resolved and Adam's own DNS alone.
  settings = pkgs.writeText "private-dns.conf" ''
    interface=tailscale0
    except-interface=lo
    bind-dynamic
    no-resolv
    no-hosts
    # Return empty AAAA and HTTPS answers for our zones instead of REFUSED.
    local=/${homelab.domains.zekurio}/
    local-ttl=30
    ${lib.concatMapStringsSep "\n" (name: "host-record=${name},${address}") names}
  '';
in {
  networking.firewall.interfaces.tailscale0 = {
    allowedTCPPorts = [53];
    allowedUDPPorts = [53];
  };

  systemd.services.private-dns = {
    description = "Private homelab DNS for Tailscale split DNS";
    wantedBy = ["multi-user.target"];
    after = ["tailscaled.service"];
    serviceConfig = {
      ExecStart = "${pkgs.dnsmasq}/bin/dnsmasq --keep-in-foreground --conf-file=${settings}";
      DynamicUser = true;
      AmbientCapabilities = ["CAP_NET_BIND_SERVICE"];
      CapabilityBoundingSet = ["CAP_NET_BIND_SERVICE"];
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
