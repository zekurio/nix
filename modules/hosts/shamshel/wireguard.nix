{
  config,
  lib,
  pkgs,
  ...
}: let
  # Public keys for the shamshel WireGuard hub (10.1.0.0/24).
  adamPub = "wLymypv2Ny8OdBPcCFYnqtal/7z6LWjUW5a4UUYIZCY=";
  pixelPub = "xpN3cqE8psF24M3CCvyBa8OK/flXrmKC0mmDQVW6oWg=";
  sachielPub = "a9gKU9BHiltUACWwbmUTompR+uD8JvYoLmvlK/CzxEE=";

  secretNames = [
    "wg_private_key"
    "wg_psk_adam"
    "wg_psk_pixel"
    "wg_psk_sachiel"
  ];
in {
  environment.systemPackages = [pkgs.wireguard-tools];

  sops.secrets = lib.genAttrs secretNames (_: {
    owner = "systemd-network";
    group = "systemd-network";
    mode = "0400";
    restartUnits = ["systemd-networkd.service"];
  });

  # Ensure decrypted WireGuard keys exist before networkd configures wg0 on boot.
  systemd.services.systemd-networkd = {
    after = ["sops-install-secrets.service"];
    wants = ["sops-install-secrets.service"];
  };

  systemd.network = {
    netdevs."20-wg0" = {
      netdevConfig = {
        Kind = "wireguard";
        Name = "wg0";
        MTUBytes = "1420";
      };
      wireguardConfig = {
        ListenPort = 51820;
        PrivateKeyFile = config.sops.secrets.wg_private_key.path;
      };
      wireguardPeers = [
        {
          # adam dials out to shamshel and routes home targets for pixel/sachiel.
          PublicKey = adamPub;
          PresharedKeyFile = config.sops.secrets.wg_psk_adam.path;
          AllowedIPs = [
            "10.1.0.4/32"
            "10.0.30.1/32"
            "10.0.30.2/32"
            "10.0.0.3/32"
          ];
        }
        {
          # Pixel
          PublicKey = pixelPub;
          PresharedKeyFile = config.sops.secrets.wg_psk_pixel.path;
          AllowedIPs = ["10.1.0.2/32"];
        }
        {
          # Sachiel
          PublicKey = sachielPub;
          PresharedKeyFile = config.sops.secrets.wg_psk_sachiel.path;
          AllowedIPs = ["10.1.0.3/32"];
        }
      ];
    };

    networks."20-wg0" = {
      matchConfig.Name = "wg0";
      address = ["10.1.0.1/24"];
      routes = [
        {Destination = "10.0.30.1/32";}
        {Destination = "10.0.30.2/32";}
        {Destination = "10.0.0.3/32";}
      ];
      networkConfig.IPv4Forwarding = true;
    };
  };

  networking.firewall = {
    allowedUDPPorts = [51820];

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
