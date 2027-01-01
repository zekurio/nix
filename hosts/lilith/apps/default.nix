# Apps that need no configuration of their own.
{
  inputs,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) system;
  inherit (inputs.llm-agents.packages.${system}) pi t3code;
in {
  environment.systemPackages = [
    pkgs.ddcutil
    pkgs.legcord
    pkgs.libnotify
    pkgs.mpv
    pkgs.wl-clipboard
    pkgs.zed-editor
    # The stock desktop wrapper adds every bundled agent to PATH.
    (t3code.override {
      providerPackages = [pi pkgs.git pkgs.gh pkgs.openssh];
    }).desktop
    inputs.lumen.packages.${system}.default
    inputs.sonora.packages.${system}.default
    # With module updates off, the client cannot download spellcheck
    # dictionaries itself.
    (inputs.fluxer-nix.packages.${system}.fluxer-desktop.override {
      hunspellDictionaries = with pkgs.hunspellDicts; [de_AT en_US];
    })
  ];

  services.printing.enable = true;
}
