{
  inputs,
  pkgs,
  ...
}: let
  username = "zekurio";
in {
  imports = [inputs.home-manager.nixosModules.home-manager];

  modules.ssh.users = [username];

  security.sudo.extraRules = [
    {
      users = [username];
      commands = [
        {
          command = "ALL";
          options = ["NOPASSWD"];
        }
      ];
    }
  ];

  programs = {
    vim = {
      enable = true;
      defaultEditor = true;
    };
  };

  environment.shells = [
    pkgs.bashInteractive
    pkgs.nushell
  ];

  users = {
    defaultUserShell = pkgs.bashInteractive;

    users.${username} = {
      shell = pkgs.bashInteractive;
      uid = 1000;
      isNormalUser = true;
      # A yescrypt hash of a strong password; committing it is an accepted
      # trade-off (offline cracking is infeasible, and SSH password auth is
      # disabled everywhere anyway).
      hashedPassword = "$y$j9T$WeZ0opXmn8yWxOwDH6/bL0$wtARyV6xTpo4OYgGpy9W0EAhJtJPYWXlwqaaVsfZQN/";
      extraGroups = [
        "wheel"
        "users"
        "video"
        "input"
        "i2c"
      ];
      group = username;
    };

    groups.${username}.gid = 1000;
  };
}
