{
  config,
  lib,
  ...
}: let
  cfg = config.modules.ssh;
in {
  options.modules.ssh = {
    enable =
      lib.mkEnableOption "the unified OpenSSH server with pinned authorized keys"
      // {
        default = true;
      };

    authorizedKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        # SHA256:AEqqtfleK9oyDp4rR39lzPK7n8baHs/JpAAPmxrZX6s // sachiel
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOouTDCWmX0uzw4yUOnopze4G50YjhgNV2Qv5mIF0XYQ"
        # SHA256:veNcDCLvAuY0DhyROsIplsxZG+R6ugEGDOWg3EX/0YA // lilith
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILk8mZtDghBxWKvcZAPoGu9bIMK2c2ClBRD5yIeEpfAJ"
        # SHA256:Irmy4a5KEHwokp0/d2yCR2O4Hd8SGr56toUQBL00PHA // adam
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFOkmYfqv/9dCuR6yLGxao2VqR/gILe8ctZMijsaZ9AH"
        # SHA256:IpC9uw4iWc3M17qPCgyM5joQopwdWyAgN8pmI7+bvjs // pixel
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO9xfz+oDX0+1cDA1TKAA16Kb7NTr34fG5u9vXfZIQRX"
      ];
      description = ''
        SSH public keys accepted for every user in modules.ssh.users. Pinned
        in the repo so a rebuild alone fully reproduces access on a fresh
        host. Rotate by editing this list and rebuilding.
      '';
    };

    users = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Login users that accept authorizedKeys.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.openssh = {
      enable = true;
      # Drop the default 4096-bit RSA host key; keep the PQ-hybrid host key
      # alongside Ed25519 for clients whose OpenSSH predates ML-DSA.
      hostKeys = [
        {
          path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
          type = "mldsa44-ed25519";
        }
        {
          path = "/etc/ssh/ssh_host_ed25519_key";
          type = "ed25519";
        }
      ];
      settings = {
        # Terminal capability hints let remote TUIs retain truecolor and
        # terminal-specific behavior; these are not credentials.
        AcceptEnv = ["COLORTERM" "TERM_PROGRAM"];
        AuthenticationMethods = lib.mkDefault "publickey";
        PasswordAuthentication = lib.mkDefault false;
        KbdInteractiveAuthentication = lib.mkDefault false;
        PermitRootLogin = lib.mkDefault "no";
        # Require post-quantum hybrid KEX and 256-bit AEAD ciphers so an
        # active attacker cannot downgrade sessions to classical KEX or
        # 128-bit symmetric keys.
        KexAlgorithms = [
          "mlkem768x25519-sha256"
          "mlkem768nistp256-sha256"
          "sntrup761x25519-sha512"
          "sntrup761x25519-sha512@openssh.com"
        ];
        Ciphers = [
          "chacha20-poly1305@openssh.com"
          "aes256-gcm@openssh.com"
        ];
        Macs = [
          "hmac-sha2-512-etm@openssh.com"
          "hmac-sha2-256-etm@openssh.com"
        ];
        PubkeyAcceptedAlgorithms = lib.concatStringsSep "," [
          "ssh-mldsa44-ed25519"
          "ssh-mldsa44-ed25519-cert"
          "ssh-ed25519"
          "ssh-ed25519-cert-v01@openssh.com"
          "sk-ssh-ed25519@openssh.com"
          "sk-ssh-ed25519-cert-v01@openssh.com"
        ];
      };
    };

    users.users = lib.genAttrs cfg.users (_: {
      openssh.authorizedKeys.keys = cfg.authorizedKeys;
    });
  };
}
