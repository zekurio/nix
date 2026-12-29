{
  # Preserve real client IPs forwarded by shamshel's public reverse proxy.
  # shamshel (10.1.0.1) stays out of privateRanges, so private sites still
  # return 404 to any request arriving from shamshel.
  services.homelab.caddy.trustedProxies = ["10.1.0.1/32"];

  modules.wireguard = {
    address = "10.1.0.4/24";
    peers.shamshel = {
      PublicKey = "5l77KoUGtAEhwqAShRnbwuc/zr00dX3yod+Cw9GWqUQ=";
      # shamshel.zekurio.me static IPv4; avoids boot-time DNS dependency.
      Endpoint = "2.31.227.93:51820";
      AllowedIPs = ["10.1.0.0/24"];
      PersistentKeepalive = 25;
    };
  };

  # Tunnel clients reach the home network through adam.
  systemd.network.networks."10-lan".networkConfig.IPv4Forwarding = true;

  networking.firewall = {
    # Isolate the public VPS (10.1.0.1) to Caddy HTTPS on adam only, while
    # letting pixel (10.1.0.2) and sachiel (10.1.0.3) reach adam normally plus
    # forward to Flint DNS and Lilith SSH. Only Sachiel needs Mosh to Lilith.
    extraCommands = ''
      iptables -N wg-input 2>/dev/null || iptables -F wg-input
      iptables -D nixos-fw -i wg0 -j wg-input 2>/dev/null || true
      iptables -I nixos-fw 1 -i wg0 -j wg-input

      iptables -A wg-input -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
      iptables -A wg-input -s 10.1.0.1/32 -p tcp --dport 443 -j ACCEPT
      iptables -A wg-input -s 10.1.0.1/32 -p icmp -j ACCEPT
      iptables -A wg-input -s 10.1.0.1/32 -j DROP
      iptables -A wg-input -s 10.1.0.2/32 -j RETURN
      iptables -A wg-input -s 10.1.0.3/32 -j RETURN
      iptables -A wg-input -j DROP

      iptables -N wg-forward 2>/dev/null || iptables -F wg-forward
      iptables -D FORWARD -i wg0 -j wg-forward 2>/dev/null || true
      iptables -I FORWARD 1 -i wg0 -j wg-forward

      iptables -A wg-forward -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
      for client in 10.1.0.2 10.1.0.3; do
        iptables -A wg-forward -o enp42s0 -s "$client/32" -d 10.0.30.1/32 -p udp --dport 53 -j ACCEPT
        iptables -A wg-forward -o enp42s0 -s "$client/32" -d 10.0.30.1/32 -p tcp --dport 53 -j ACCEPT
        iptables -A wg-forward -o enp42s0 -s "$client/32" -d 10.0.0.3/32 -p tcp --dport 22 -j ACCEPT
      done
      iptables -A wg-forward -o enp42s0 -s 10.1.0.3/32 -d 10.0.0.3/32 -p udp --dport 60000:61000 -j ACCEPT
      iptables -A wg-forward -j DROP
    '';

    extraStopCommands = ''
      iptables -D nixos-fw -i wg0 -j wg-input 2>/dev/null || true
      iptables -F wg-input 2>/dev/null || true
      iptables -X wg-input 2>/dev/null || true

      iptables -D FORWARD -i wg0 -j wg-forward 2>/dev/null || true
      iptables -F wg-forward 2>/dev/null || true
      iptables -X wg-forward 2>/dev/null || true
    '';
  };
}
