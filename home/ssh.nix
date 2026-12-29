{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  # Keep Darwin's config parseable by Apple's /usr/bin/ssh (OpenSSH 9.9+)
  # when GUI apps bypass the Nix PATH; Linux only ships nixpkgs' OpenSSH 10.6+.
  pqKexAlgorithms =
    ["mlkem768x25519-sha256"]
    ++ lib.optional (!isDarwin) "mlkem768nistp256-sha256"
    ++ [
      "sntrup761x25519-sha512"
      "sntrup761x25519-sha512@openssh.com"
    ];
  nixosHost = name: address: {
    HostName = address;
    HostKeyAlias = name;
    KexAlgorithms = lib.concatStringsSep "," pqKexAlgorithms;
    User = "zekurio";
    SendEnv = ["COLORTERM" "TERM_PROGRAM"];
  };
  hostKeyAlgorithms =
    lib.optionals (!isDarwin) [
      "ssh-mldsa44-ed25519"
      "ssh-mldsa44-ed25519-cert"
    ]
    ++ [
      "ssh-ed25519"
      "ssh-ed25519-cert-v01@openssh.com"
      "sk-ssh-ed25519@openssh.com"
      "sk-ssh-ed25519-cert-v01@openssh.com"
      "rsa-sha2-512"
      "rsa-sha2-256"
    ];
in {
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*" =
        {
          AddKeysToAgent = "yes";
          Ciphers = "chacha20-poly1305@openssh.com,aes256-gcm@openssh.com";
          Compression = false;
          ControlMaster = "auto";
          ControlPath = "~/.ssh/master-%r@%n:%p";
          ControlPersist = "10m";
          HashKnownHosts = true;
          HostKeyAlgorithms = lib.concatStringsSep "," hostKeyAlgorithms;
          # Prefer PQ hybrid KEX; keep Curve25519 only for appliances
          # such as Flint's Dropbear.
          KexAlgorithms = lib.concatStringsSep "," (pqKexAlgorithms
            ++ [
              "curve25519-sha256"
              "curve25519-sha256@libssh.org"
            ]);
          MACs = "hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com";
          RequiredRSASize = 3072;
          ServerAliveCountMax = 3;
          ServerAliveInterval = 30;
          UserKnownHostsFile = "~/.ssh/known_hosts";
        }
        // lib.optionalAttrs isDarwin {
          IgnoreUnknown = "UseKeychain";
          UseKeychain = "yes";
        };

      "github.com" = {
        HostName = lib.mkDefault "github.com";
        IdentityFile = lib.mkDefault "~/.ssh/id_ed25519";
        KexAlgorithms = lib.concatStringsSep "," pqKexAlgorithms;
        User = lib.mkDefault "git";
      };

      # Both clients already trust Tangled's Ed25519 host key. OpenSSH
      # 10.6 otherwise prefers a different, unpinned hybrid host key.
      "tangled.org" = {
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519";
        HostKeyAlgorithms = "ssh-ed25519";
      };

      "adam adam.zekurio.me 10.0.30.2" = nixosHost "adam" "10.0.30.2";
      "lilith 10.0.0.3" = nixosHost "lilith" "10.0.0.3";
      "shamshel shamshel.zekurio.me" = nixosHost "shamshel" "shamshel.zekurio.me";
      shamshel-wg = nixosHost "shamshel" "10.1.0.1";

      flint = {
        HostName = "10.0.0.1";
        User = "root";
      };
    };
  };

  # OpenSSH only accepts a config owned by its user or by root. A sandbox
  # that maps just our uid into a user namespace shows the root-owned store
  # file behind Home Manager's symlink as `nobody`, and ssh refuses to
  # start. Install a copy we own instead, read-only because the next
  # activation overwrites it.
  home.file.".ssh/config".enable = false;
  home.activation.sshConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run ${pkgs.coreutils}/bin/install -D -m 0400 ${lib.escapeShellArg config.home.file.".ssh/config".source} "$HOME/.ssh/config"
  '';
}
