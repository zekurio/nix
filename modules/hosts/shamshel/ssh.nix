{
  # sshd itself (hardened defaults, PQ KEX, pinned authorized keys) comes from
  # modules/nixos/ssh/default.nix, matching adam and lilith.
  services.openssh.settings.AllowAgentForwarding = true;
}
