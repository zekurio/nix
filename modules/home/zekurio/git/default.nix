{
  config,
  lib,
  pkgs,
  ...
}: let
  userName = "zekurio";
  userEmail = "git@zekurio.me";

  signingKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOouTDCWmX0uzw4yUOnopze4G50YjhgNV2Qv5mIF0XYQ" # sachiel
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILk8mZtDghBxWKvcZAPoGu9bIMK2c2ClBRD5yIeEpfAJ" # lilith
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFOkmYfqv/9dCuR6yLGxao2VqR/gILe8ctZMijsaZ9AH" # adam
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO9xfz+oDX0+1cDA1TKAA16Kb7NTr34fG5u9vXfZIQRX" # pixel
  ];

  # Verify commits dated before the rotation without selecting these keys
  # for new signatures when an agent is forwarded.
  retiredSigningKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMPfrsYAgx8QD5Kmic1AfdKC6vEV9v1ZnitfDp/c+PrQ" # lilith (1Password)
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDxyfT6gCDvcoUXL6Sln2Gfqihgo4Cx4ggoXFIpxCZpq" # sachiel (1Password)
  ];

  # Hosts without a dedicated signing key can use a forwarded agent.
  gitSshSigningKeyCommand = pkgs.writeShellApplication {
    name = "git-ssh-signing-key";
    runtimeInputs = [pkgs.openssh];
    text = ''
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
in {
  config = {
    programs.git = {
      enable = true;
      lfs.enable = true;
      signing = {
        format = "ssh";
        signer = lib.mkDefault "${pkgs.openssh}/bin/ssh-keygen";
        signByDefault = true;
        allowedSigners =
          lib.concatMapStrings (key: "${userEmail} ${key}\n") signingKeys
          + lib.concatMapStrings (key: ''${userEmail} valid-before="20261219171528Z" ${key}'' + "\n") retiredSigningKeys;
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
          gpg.ssh.defaultKeyCommand = lib.mkIf (config.programs.git.signing.key == null) (lib.getExe gitSshSigningKeyCommand);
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
          key = "${config.home.homeDirectory}/.ssh/id_ed25519.pub";
          backends.ssh = {
            program = config.programs.git.signing.signer;
            "allowed-signers" = "${config.xdg.configHome}/git/allowed_signers";
          };
        };

        revsets.git-sign-on-push = "~signed() & mine()";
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
