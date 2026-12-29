# shamshel is the WireGuard hub. adam dials out to it and routes the home
# network for the mobile clients.
{
  modules.wireguard = {
    address = "10.1.0.1/24";
    peers = {
      adam = {
        PublicKey = "wLymypv2Ny8OdBPcCFYnqtal/7z6LWjUW5a4UUYIZCY=";
        AllowedIPs = [
          "10.1.0.4/32"
          "10.0.30.1/32"
          "10.0.30.2/32"
          "10.0.0.3/32"
        ];
      };
      pixel = {
        PublicKey = "xpN3cqE8psF24M3CCvyBa8OK/flXrmKC0mmDQVW6oWg=";
        AllowedIPs = ["10.1.0.2/32"];
      };
      sachiel = {
        PublicKey = "s+Wf6cx4NXRJxDDuNkyg7Dy9ch6mkOL4wZPeJfJr7Ew=";
        AllowedIPs = ["10.1.0.3/32"];
      };
    };
  };

  systemd.network = {
    netdevs."20-wg0".wireguardConfig.ListenPort = 51820;
    networks."20-wg0".routes = [
      {Destination = "10.0.30.1/32";}
      {Destination = "10.0.30.2/32";}
      {Destination = "10.0.0.3/32";}
    ];
  };

  # Keep Mosh off the public interface. SSH remains available without the tunnel.
  programs.mosh.openFirewall = false;
  networking.firewall = {
    allowedUDPPorts = [51820];
    interfaces.wg0.allowedUDPPortRanges = [
      {
        from = 60000;
        to = 61000;
      }
    ];

    # Only allow wg0 forwarding between pixel/sachiel (10.1.0.2-3) and the home
    # targets routed through adam; block exit-node abuse out the WAN interface.
    extraCommands = ''
      iptables -N wg-forward 2>/dev/null || iptables -F wg-forward
      iptables -D FORWARD -i wg0 -j wg-forward 2>/dev/null || true
      iptables -I FORWARD 1 -i wg0 -j wg-forward

      iptables -A wg-forward -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
      for client in 10.1.0.2 10.1.0.3; do
        for dest in 10.1.0.4 10.0.30.1 10.0.30.2 10.0.0.3; do
          iptables -A wg-forward -o wg0 -s "$client/32" -d "$dest/32" -j ACCEPT
        done
      done
      iptables -A wg-forward -j DROP
    '';

    extraStopCommands = ''
      iptables -D FORWARD -i wg0 -j wg-forward 2>/dev/null || true
      iptables -F wg-forward 2>/dev/null || true
      iptables -X wg-forward 2>/dev/null || true
    '';
  };
}
