# The wg0 tunnel between the servers and mobile clients (docs/dns.md). shamshel
# is the hub; each host lists its peers and firewalls the tunnel itself.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.wireguard;
  secret = name: config.sops.secrets.${name}.path;
in {
  options.modules.wireguard = {
    address = lib.mkOption {
      type = lib.types.str;
      description = "This host's address in the 10.1.0.0/24 tunnel network.";
    };
    peers = lib.mkOption {
      type = lib.types.attrsOf lib.types.attrs;
      description = ''
        systemd.netdev [WireGuardPeer] settings by peer name. The preshared
        key comes from the sops secret wg_psk_<name>.
      '';
    };
  };

  config = {
    environment.systemPackages = [pkgs.wireguard-tools];

    sops.secrets = lib.genAttrs (["wg_private_key"] ++ map (name: "wg_psk_${name}") (lib.attrNames cfg.peers)) (_: {
      owner = "systemd-network";
      group = "systemd-network";
      mode = "0400";
      restartUnits = ["systemd-networkd.service"];
    });

    # Ensure decrypted keys exist before networkd configures wg0 on boot.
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
        wireguardConfig.PrivateKeyFile = secret "wg_private_key";
        wireguardPeers = lib.mapAttrsToList (name: peer: peer // {PresharedKeyFile = secret "wg_psk_${name}";}) cfg.peers;
      };
      networks."20-wg0" = {
        matchConfig.Name = "wg0";
        address = [cfg.address];
        networkConfig.IPv4Forwarding = true;
      };
    };
  };
}
