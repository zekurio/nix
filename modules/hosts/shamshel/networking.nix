{
  networking = {
    hostName = "shamshel";
    networkmanager.enable = false;
  };

  services.resolved.settings.Resolve = {
    DNS = [
      "1.1.1.1"
      "1.0.0.1"
    ];
    FallbackDNS = [
      "9.9.9.9"
    ];
    DNSStubListener = true;
  };

  # Hetzner Cloud assigns IPv4 via DHCP and routes a static /64 for IPv6.
  systemd.network.networks."10-wan" = {
    matchConfig.Driver = "virtio_net";
    networkConfig = {
      DHCP = "ipv4";
      Address = "2a01:4f8:1c16:a952::1/64";
      Gateway = "fe80::1";
    };
    dhcpV4Config = {
      UseDNS = false;
      UseNTP = true;
    };
  };
}
