{
  lib,
  pkgs,
  ...
}: {
  # shamshel is a headless public service host: skip Home Manager's dev/agent
  # toolchain, desktop/XDG assets, docs, nix-ld, and extra shells.
  modules.homeManager.enable = false;

  environment.shells = lib.mkForce [pkgs.bashInteractive];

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
