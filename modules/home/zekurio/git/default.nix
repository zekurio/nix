{
  config,
  lib,
  pkgs,
  ...
}: let
  userName = "zekurio";
  userEmail = "git@zekurio.me";

  signingKeysByItem = {
    "zekurio@adam" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFOkmYfqv/9dCuR6yLGxao2VqR/gILe8ctZMijsaZ9AH";
    "zekurio@lilith" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMPfrsYAgx8QD5Kmic1AfdKC6vEV9v1ZnitfDp/c+PrQ";
    "zekurio@pixel" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO9xfz+oDX0+1cDA1TKAA16Kb7NTr34fG5u9vXfZIQRX";
    "zekurio@sachiel" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDxyfT6gCDvcoUXL6Sln2Gfqihgo4Cx4ggoXFIpxCZpq";
  };
  signingKeys = lib.attrValues signingKeysByItem;

  # Apps may inherit a different agent from the desktop session. Only override
  # SSH_AUTH_SOCK when the configured local socket exists so forwarded SSH
  # agents keep working over remote sessions.
  signingAgentSocket = config.home.sessionVariables.SSH_AUTH_SOCK or null;
  signingAgentEnvironment = lib.optionalString (signingAgentSocket != null) ''
    if [ -S ${lib.escapeShellArg signingAgentSocket} ]; then
      export SSH_AUTH_SOCK=${lib.escapeShellArg signingAgentSocket}
    fi
  '';

  gitSshSigningKeyCommand = pkgs.writeShellApplication {
    name = "git-ssh-signing-key";
    runtimeInputs = [pkgs.openssh];
    text = ''
      ${signingAgentEnvironment}
      if ! agent_keys="$(ssh-add -L 2>&1)"; then
        printf 'git-ssh-signing-key: ssh-add -L failed: %s\n' "$agent_keys" >&2
        exit 1
      fi

      case "$agent_keys" in
        ${lib.concatMapStrings (key: ''
          *"${key}"*)
            printf '%s\n' "key::${key}"
            ;;
        '')
        signingKeys}
        *)
          printf '%s\n' "No configured Git SSH signing key found in SSH agent" >&2
          exit 1
          ;;
      esac
    '';
  };

  sshSigner =
    if signingAgentSocket != null
    then
      lib.getExe (pkgs.writeShellApplication {
        name = "git-ssh-sign";
        text = ''
          ${signingAgentEnvironment}
          exec ${pkgs.openssh}/bin/ssh-keygen "$@"
        '';
      })
    else "${pkgs.openssh}/bin/ssh-keygen";

  jjSigningKey =
    if config.ssh.onePasswordItem != null && lib.hasAttr config.ssh.onePasswordItem signingKeysByItem
    then signingKeysByItem.${config.ssh.onePasswordItem}
    else "${config.home.homeDirectory}/.ssh/id_ed25519.pub";
in {
  config = {
    programs.git = {
      enable = true;
      lfs.enable = true;
      signing = {
        format = "ssh";
        signer = sshSigner;
        signByDefault = true;
        allowedSigners = lib.concatMapStrings (key: "${userEmail} ${key}\n") signingKeys;
      };
      # A whole-section mkIf, because `credential.helper = mkIf …` would
      # still leave an empty [credential] section on Linux.
      settings = lib.mkMerge [
        {
          user = {
            name = userName;
            email = userEmail;
          };
          init.defaultBranch = "main";
          pull.rebase = true;
          rebase.autoStash = true;
          gpg.ssh.defaultKeyCommand = lib.getExe gitSshSigningKeyCommand;
        }
        # Clear the osxkeychain helper inherited from the Darwin Git package.
        (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {credential.helper = "";})
      ];
    };

    programs.jujutsu = {
      enable = true;
      settings = {
        user = {
          name = userName;
          email = userEmail;
        };

        signing = {
          behavior = "drop";
          backend = "ssh";
          key = jjSigningKey;
          backends.ssh = {
            program = sshSigner;
            "allowed-signers" = "${config.xdg.configHome}/git/allowed_signers";
          };
        };

        git = {
          "sign-on-push" = true;
        };
      };
    };

    programs.difftastic = {
      enable = true;
      git = {
        enable = true;
        # Keep `git diff` as plain unified diff for scripts and agents;
        # use `git difftool` or `jj diff --tool difft` for structural diffs.
        mode = "difftool";
      };
    };
  };
}
