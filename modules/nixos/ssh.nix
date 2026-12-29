{lib, ...}: {
  # Pinned in the repo so a rebuild alone fully reproduces access on a fresh
  # host.
  users.users.zekurio.openssh.authorizedKeys.keys = import ../common/_ssh-keys.nix;

  programs.mosh.enable = true;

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
      AuthenticationMethods = "publickey";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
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
}
