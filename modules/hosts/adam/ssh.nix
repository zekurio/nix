let
  sshKey = "/home/zekurio/.ssh/id_ed25519";
in {
  # sshd itself (hardened defaults + pinned keys) comes from modules.ssh.
  services.openssh.settings.AllowAgentForwarding = true;
  # Flint permits LAN and WireGuard access without forwarding this port from WAN.
  services.openssh.ports = [2200];

  home-manager.users.zekurio = {
    programs.keychain = {
      enable = true;
      keys = [sshKey];
    };

    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings."github.com" = {
        IdentityFile = sshKey;
        IdentitiesOnly = true;
        AddKeysToAgent = "yes";
      };
    };

    programs.git.signing.key = sshKey;
  };
}
