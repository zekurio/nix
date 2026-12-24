# What adam and shamshel have in common. Values that depend on a machine's
# size live in its limits.nix.
{
  system.autoUpgrade = {
    dates = "Sun *-*-* 03:00:00";
    persistent = false;
  };

  # sshd itself is hardened in modules/nixos/ssh.nix.
  services.openssh.settings.AllowAgentForwarding = true;

  # Keep system-wide oomd off the whole system.slice and opt individual
  # heavy slices and services into ManagedOOMMemoryPressure instead.
  systemd.oomd = {
    enable = true;
    enableRootSlice = false;
    enableSystemSlice = false;
    enableUserSlices = false;
  };

  # Keep /tmp on disk rather than tmpfs: a RAM-backed /tmp fills with scratch
  # trees from coding agents and builds and pushes live services into swap.
  # Wipe it on boot and age out stale files after three days instead of
  # systemd's ten-day default.
  boot.tmp.cleanOnBoot = true;
  systemd.tmpfiles.settings."10-tmp-age"."/tmp".q = {
    mode = "1777";
    user = "root";
    group = "root";
    age = "3d";
  };
}
