# Rebuilds must never steal frametime from a running game. The idle classes
# yield entirely under load.
{
  nix = {
    daemonCPUSchedPolicy = "idle";
    daemonIOSchedClass = "idle";
  };

  # Builds main in the background and only makes it the boot default, so a
  # running session never changes underneath. The next reboot boots main,
  # discarding any unpushed generation switched to from the local checkout.
  system.autoUpgrade = {
    operation = "boot";
    dates = "daily";
    randomizedDelaySec = "30min";
  };

  # The flake is evaluated in this unit, not by the daemon, and evaluation
  # alone takes a core for half a minute.
  systemd.services.nixos-upgrade.serviceConfig = {
    CPUSchedulingPolicy = "idle";
    IOSchedulingClass = "idle";
    Nice = 19;
  };
}
