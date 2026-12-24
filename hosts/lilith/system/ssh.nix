{
  config,
  lib,
  pkgs,
  ...
}: let
  user = config.users.users.zekurio;
  socket = "/run/user/${toString user.uid}/ssh-agent";
  key = "${user.home}/.ssh/id_ed25519";

  # pam_exec writes PAM_AUTHTOK on stdin with a trailing NUL byte.
  pamSshAskpass = pkgs.writeShellScript "pam-ssh-askpass" ''
    exec ${pkgs.coreutils}/bin/tr -d '\0' <&3
  '';

  # Feed the login password to ssh-add over an inherited pipe so it never
  # touches disk, argv or environment variables. Runs only for zekurio while
  # the lingered user ssh-agent is already listening before desktop login.
  pamSshUnlock = pkgs.writeShellScript "pam-ssh-unlock" ''
    set -u
    [ "''${PAM_USER:-}" = ${lib.escapeShellArg user.name} ] || exit 0
    [ "''${PAM_TYPE:-}" = "auth" ] || exit 0
    [ -S ${lib.escapeShellArg socket} ] || exit 0
    [ -r ${lib.escapeShellArg key} ] || exit 0

    exec 3<&0
    export SSH_AUTH_SOCK=${lib.escapeShellArg socket}
    export SSH_ASKPASS=${pamSshAskpass}
    export SSH_ASKPASS_REQUIRE=force

    if ${pkgs.util-linux}/bin/setpriv --reuid=${lib.escapeShellArg user.name} --regid=${lib.escapeShellArg user.group} --clear-groups -- \
      ${pkgs.openssh}/bin/ssh-add -T ${lib.escapeShellArg "${key}.pub"} </dev/null >/dev/null 2>&1 3<&-; then
      exit 0
    fi

    ${pkgs.util-linux}/bin/setpriv --reuid=${lib.escapeShellArg user.name} --regid=${lib.escapeShellArg user.group} --clear-groups -- \
      ${pkgs.openssh}/bin/ssh-add ${lib.escapeShellArg key} </dev/null >/dev/null 2>&1 || true
    exit 0
  '';
in {
  # Keep the agent alive when the last SSH session ends before desktop login.
  users.users.zekurio.linger = true;
  # GCR otherwise points desktop services at a second agent.
  services.gnome.gcr-ssh-agent.enable = false;

  # greetd includes login's auth stack. Run after unix-early populates
  # PAM_AUTHTOK and before the sufficient pam_unix rule short-circuits.
  security.pam.services.login.rules.auth.ssh-unlock = {
    order = config.security.pam.services.login.rules.auth.unix.order - 500;
    control = "optional";
    modulePath = "${pkgs.pam}/lib/security/pam_exec.so";
    args = [
      "quiet"
      "expose_authtok"
      "${pamSshUnlock}"
    ];
  };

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
