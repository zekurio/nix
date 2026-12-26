# Apps that need no configuration of their own.
{
  inputs,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) system;
in {
  environment.systemPackages = [
    pkgs.ddcutil
    pkgs.legcord
    pkgs.libnotify
    pkgs.mpv
    pkgs.wl-clipboard
    pkgs.zed-editor
    inputs.lumen.packages.${system}.default
    inputs.sonora.packages.${system}.default
    # With module updates off, the client cannot download spellcheck
    # dictionaries itself.
    (inputs.fluxer-nix.packages.${system}.fluxer-desktop.override {
      hunspellDictionaries = with pkgs.hunspellDicts; [de_AT en_US];
    })
  ];

  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };

  services.printing.enable = true;
}
