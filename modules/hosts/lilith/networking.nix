{
  config,
  pkgs,
  ...
}: let
  sleepTargets = [
    "suspend.target"
    "hibernate.target"
    "hybrid-sleep.target"
    "suspend-then-hibernate.target"
  ];
in {
  networking = {
    hostName = "lilith";
    networkmanager = {
      enable = true;
      dns = "systemd-resolved";
      unmanaged = ["interface-name:eno1"];
    };
  };

  # NetworkManager drops routes when logind announces sleep, before the
  # kernel syncs the hard NFS mount. networkd keeps eno1 configured through
  # that sync; the kernel suspends the NIC afterwards. NM still owns Wi-Fi.
  systemd.network = {
    # Match before udev assigns eno1. This link replaces the default naming policy.
    links."10-lan" = {
      matchConfig.PermanentMACAddress = "18:c0:4d:0c:2b:25";
      linkConfig = {
        Name = "eno1";
        WakeOnLan = "magic";
      };
    };
    # NetworkManager handles Wi-Fi. Its connection cannot satisfy networkd's
    # Ethernet wait when eno1 has no carrier.
    wait-online.enable = false;
    networks."10-lan" = {
      matchConfig.Name = "eno1";
      networkConfig = {
        DHCP = "yes";
        IPv6AcceptRA = true;
      };
      dhcpV4Config = {
        # Preserve the MAC-based identity used for the router's DHCP lease.
        ClientIdentifier = "mac";
        # Beat NetworkManager's default Wi-Fi metric (600) so wired wins when
        # both interfaces are up; networkd defaults to 1024.
        RouteMetric = 100;
      };
      ipv6AcceptRAConfig.RouteMetric = 100;
    };
  };

  # On resume, networkd's PrepareForSleep handler triggers a soft reconfigure
  # that can race with in-flight DHCPv4 route setup after carrier returns,
  # dropping eno1's default route and leaving it stuck in `configuring`.
  systemd.services.eno1-resume = {
    description = "Recover eno1 if networkd stalls after resume";
    wantedBy = sleepTargets;
    after = sleepTargets;
    path = [
      config.systemd.package
      pkgs.iproute2
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      # Let PrepareForSleep's reconfigure and any route teardown finish first.
      sleep 2
      for _ in 1 2 3 4; do
        read -r _ _ _ oper setup < <(networkctl list --no-legend eno1) || true
        if [ "$setup" = "configured" ] && [ -n "$(ip -4 route show default dev eno1)" ]; then
          exit 0
        fi
        sleep 1
      done
      read -r _ _ _ oper setup < <(networkctl list --no-legend eno1) || true
      if [ "$oper" != "no-carrier" ] && [ "$oper" != "off" ] && {
        [ "$setup" != "configured" ] || [ -z "$(ip -4 route show default dev eno1)" ]
      }; then
        networkctl reconfigure eno1
      fi
    '';
  };

  users.users.zekurio.extraGroups = ["networkmanager"];
}
