{
  config,
  lib,
  ...
}: {
  system.autoUpgrade = {
    enable = lib.mkDefault true;
    flake = lib.mkDefault "github:zekurio/nix/main#${config.networking.hostName}";
    allowReboot = lib.mkDefault false;
  };
}
