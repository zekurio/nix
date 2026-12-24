# Home Manager's NixOS and nix-darwin modules set the username and home
# directory from users.users.
{
  config,
  lib,
  pkgs,
  ...
}: {
  home = {
    stateVersion = lib.mkDefault "25.05";
    enableNixpkgsReleaseCheck = lib.mkDefault false;
    sessionPath = ["$HOME/.local/bin"];
    sessionVariables.SOPS_AGE_KEY_FILE = "${config.xdg.configHome}/sops/age/keys.txt";

    packages = with pkgs; [
      age
      devenv
      duf
      dust
      envsubst
      gh
      nil
      nixd
      nodejs
      sops
    ];
  };

  # nh evaluates as the user and only elevates for activation, so a plain
  # git flake works without the `path:` workaround root needs for a
  # user-owned checkout. Garbage collection stays with nix.gc.
  programs.nh = {
    enable = true;
    flake = "${config.home.homeDirectory}/Git/nix";
  };
}
