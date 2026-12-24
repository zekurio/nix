let
  sshKey = "/home/zekurio/.ssh/id_ed25519";
in {
  home-manager.users.zekurio = {
    # Enable truecolor output for terminal applications.
    home.sessionVariables.COLORTERM = "truecolor";

    programs.keychain = {
      enable = true;
      keys = [sshKey];
    };

    programs.ssh.settings."github.com" = {
      IdentityFile = sshKey;
      IdentitiesOnly = true;
      AddKeysToAgent = "yes";
    };

    programs.git.signing.key = sshKey;
  };
}
