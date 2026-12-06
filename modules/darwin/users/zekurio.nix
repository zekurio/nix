{
  inputs,
  lib,
  pkgs,
  ...
}: let
  username = "zekurio";
  homeDirectory = "/Users/${username}";
in {
  imports = [inputs.home-manager.darwinModules.home-manager];

  system.primaryUser = username;

  # nix-darwin contributes "root" at the same priority; mkBefore keeps our
  # entries first in /etc/nix/nix.conf.
  nix.settings.trusted-users = lib.mkBefore [
    "root"
    "@admin"
    username
  ];

  programs.bash.enable = true;
  environment.shells = [
    pkgs.bashInteractive
    pkgs.nushell
  ];
  users.knownUsers = [username];
  users.users.${username} = {
    uid = 501;
    gid = 20;
    description = "Michael";
    home = homeDirectory;
    shell = pkgs.bashInteractive;
  };
}
