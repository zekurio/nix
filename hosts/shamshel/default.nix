# Headless public VPS for Fluxer, and the proxy in front of adam's public
# services.
{
  lib,
  pkgs,
  ...
}: {
  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "shamshel";
  # DO NOT TOUCH THIS
  system.stateVersion = "26.11";

  services.homelab.fluxer.enable = true;

  services.postgresqlBackup = {
    enable = true;
    backupAll = true;
    compression = "zstd";
    startAt = "*-*-* 04:00:00";
  };

  environment = {
    systemPackages = [
      pkgs.jq
      pkgs.kitty.terminfo
    ];
    sessionVariables.COLORTERM = "truecolor";
    shells = lib.mkForce [pkgs.bashInteractive];
  };

  # Keep the system small: skip Home Manager's dev and agent toolchain,
  # desktop and XDG assets, docs, nix-ld, and extra shells.
  modules.homeManager.enable = false;
  programs = {
    nano.enable = false;
    nix-ld.enable = lib.mkForce false;
  };
  documentation.enable = false;
  fonts.fontconfig.enable = lib.mkForce false;
  boot.enableContainers = false;
  xdg = {
    icons.enable = false;
    mime.enable = false;
    sounds.enable = false;
  };
}
