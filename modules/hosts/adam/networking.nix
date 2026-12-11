{config, ...}: {
  networking = {
    hostName = "adam";
    networkmanager.enable = false;
    hosts = {
      # The auth name must resolve to adam's LAN address, not loopback:
      # systemd-resolved hands /etc/hosts entries to containers, where
      # 127.0.0.1 is the container itself, and Fluxer's SSO validation
      # rejects loopback issuers outright.
      "10.0.30.2" = ["auth.${config.services.homelab.domains.zekurio}"];
    };
  };

  services.resolved.settings.Resolve = {
    DNS = ["10.0.30.1"];
    DNSSEC = false;
    Domains = ["~."];
    FallbackDNS = [];
    DNSStubListener = true;
  };

  systemd.network.networks."10-lan" = {
    matchConfig.Name = "enp42s0";
    networkConfig = {
      DHCP = "yes";
      DNS = "10.0.30.1";
    };
    dhcpV4Config = {
      UseDNS = false;
      UseNTP = true;
    };
  };
}
