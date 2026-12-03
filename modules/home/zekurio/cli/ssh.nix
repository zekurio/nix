{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.ssh;
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  agentSocket =
    if isDarwin
    then "${config.home.homeDirectory}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
    else "${config.home.homeDirectory}/.1password/agent.sock";
  # Keep Darwin's config parseable by Apple's /usr/bin/ssh (OpenSSH 9.9+)
  # when GUI apps bypass the Nix PATH; Linux only ships nixpkgs' OpenSSH 10.6+.
  pqKexAlgorithms =
    ["mlkem768x25519-sha256"]
    ++ lib.optional (!isDarwin) "mlkem768nistp256-sha256"
    ++ [
      "sntrup761x25519-sha512"
      "sntrup761x25519-sha512@openssh.com"
    ];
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
  options.ssh.onePasswordItem = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "zekurio@lilith";
    description = "1Password SSH key item name for this host. Enables the 1Password SSH agent when set.";
  };

  config = lib.mkMerge [
    {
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

          # AdGuard on Flint resolves this to Adam's LAN address. Away from
          # home, Flint's advertised subnet route carries that address over
          # Tailscale. HostKeyAlias keeps one known-host identity.
          "adam adam.zekurio.me" = {
            HostName = "adam.zekurio.me";
            HostKeyAlias = "adam";
            KexAlgorithms = lib.concatStringsSep "," pqKexAlgorithms;
            # Matches modules/hosts/adam/ssh.nix; HostKeyAlias keeps the
            # known-host entry free of the port.
            Port = 2200;
            User = "zekurio";
            # Pass terminal capabilities to remote CLI tools.
            SendEnv = ["COLORTERM" "TERM_PROGRAM"];
          };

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

    (lib.mkIf (cfg.onePasswordItem != null) {
      home = {
        sessionVariables.SSH_AUTH_SOCK = agentSocket;
        file.".config/1Password/ssh/agent.toml".text = ''
          [[ssh-keys]]
          item = ${builtins.toJSON cfg.onePasswordItem}
        '';
      };

      programs.ssh.settings = {
        "*" = {
          AddKeysToAgent = lib.mkForce "no";
          # OpenSSH splits unquoted paths at spaces (macOS Group Containers).
          IdentityAgent =
            if isDarwin
            then ''"${agentSocket}"''
            else agentSocket;
          IdentityFile = "none";
        };
        "github.com".IdentityFile = lib.mkForce null;
      };
    })
  ];
}
