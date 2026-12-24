{
  home-manager.users.zekurio = {config, ...}: let
    key = "${config.home.homeDirectory}/.ssh/id_ed25519";
  in {
    programs.git.signing.key = "${key}.pub";
    programs.ssh.settings."*".IdentitiesOnly = true;

    # Git signing and the Nix OpenSSH client may run before Apple's ssh
    # has loaded the key. Populate the login agent from Keychain once.
    launchd.agents.ssh-login-key = {
      enable = true;
      config = {
        Label = "me.zekurio.ssh-login-key";
        ProgramArguments = ["/usr/bin/ssh-add" "--apple-use-keychain" key];
        EnvironmentVariables.SSH_ASKPASS_REQUIRE = "never";
        RunAtLoad = true;
      };
    };
  };
}
