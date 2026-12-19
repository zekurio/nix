{
  config,
  pkgs,
  ...
}: let
  user = config.users.users.zekurio;
  socket = "/run/user/${toString user.uid}/ssh-agent";
  key = "${user.home}/.ssh/id_ed25519";
in {
  # Keep the agent alive when the last SSH session ends before desktop login.
  users.users.zekurio.linger = true;
  # GCR otherwise points desktop services at a second agent.
  services.gnome.gcr-ssh-agent.enable = false;
  home-manager.users.zekurio = {
    services.ssh-agent.enable = true;
    programs.ssh.settings."*" = {
      IdentityAgent = socket;
      IdentitiesOnly = true;
    };
    # Non-interactive SSH commands skip the login shell's agent setup.
    programs.git.signing = {
      key = "${key}.pub";
      signer = toString (pkgs.writeShellScript "git-ssh-sign" ''
        export SSH_AUTH_SOCK=${socket}
        exec ${pkgs.openssh}/bin/ssh-keygen "$@"
      '');
    };
    home.file.".ssh/unlock".source = pkgs.writeShellScript "ssh-unlock" ''
      export SSH_AUTH_SOCK=${socket}
      export SSH_ASKPASS_REQUIRE=never
      exec ${pkgs.openssh}/bin/ssh-add ${key}
    '';
  };
}
