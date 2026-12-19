{
  inputs,
  pkgs,
  ...
}: let
  username = "zekurio";
in {
  imports = [inputs.home-manager.nixosModules.home-manager];

  modules.ssh.users = [username];

  # Retire only the temporary link from the SSH key rotation, once sshd's
  # managed file has both keys. Drop this after all three hosts have switched.
  systemd.services.retire-ssh-migration-link = {
    description = "Retire the temporary SSH key rotation link";
    wantedBy = ["multi-user.target"];
    unitConfig.ConditionPathIsSymbolicLink = "/home/${username}/.ssh/authorized_keys";
    serviceConfig = {
      Type = "oneshot";
      User = username;
    };
    path = [pkgs.gawk];
    script = ''
      link="$HOME/.ssh/authorized_keys"
      if [ "$(readlink "$link" || true)" = "$HOME/.local/state/ssh-migration/authorized_keys" ]; then
        managed=/etc/ssh/authorized_keys.d/${username}
        if [ -r "$managed" ] && [ -s "$link" ] && \
          awk 'FILENAME == ARGV[1] { keys[$1 FS $2] = 1; next }
               !(($1 FS $2) in keys) { exit 1 }' "$managed" "$link"; then
          unlink "$link"
        fi
      fi
    '';
  };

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
