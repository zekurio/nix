{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.podman;
in {
  options.modules.podman = {
    enable = lib.mkEnableOption "Rootless Podman container stack";

    autoPrune = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to periodically prune unused Podman resources.";
      };
      dates = lib.mkOption {
        type = lib.types.str;
        default = "daily";
        description = "Systemd calendar specification used for Podman auto-prune.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation = {
      podman = {
        enable = true;
        dockerSocket.enable = true;
        autoPrune = {
          enable = cfg.autoPrune.enable;
          dates = cfg.autoPrune.dates;
        };
      };
      oci-containers.backend = "podman";
    };

    systemd.network.networks."99-podman" = lib.mkIf config.networking.useNetworkd {
      matchConfig.Name = "podman0 veth*";
      networkConfig.DHCP = "no";
      linkConfig.Unmanaged = true;
    };

    users.users.zekurio.extraGroups = ["podman"];

    environment.systemPackages = [pkgs.podman-compose];
  };
}
