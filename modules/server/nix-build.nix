# Keeps Nix work from starving the services. Each host sets the memory and CPU
# ceilings of nix-build.slice in its limits.nix.
{lib, ...}: let
  confined = {
    Slice = "nix-build.slice";
    OOMScoreAdjust = 500;
  };
in {
  nix = {
    settings = {
      max-jobs = 1;
      cores = 2;
      max-substitution-jobs = 2;
      # Keep unpacked sources and compiler output out of /tmp.
      build-dir = "/var/lib/nix-build";
    };
    daemonCPUSchedPolicy = "batch";
    daemonIOSchedClass = "idle";
    daemonIOSchedPriority = 7;

    # adam rebuilds several times a day, so the shared weekly sweep of
    # week-old generations left ~60 GB of dead store paths on the SSD.
    gc = {
      dates = "daily";
      options = "--delete-older-than 3d";
    };
  };

  systemd.tmpfiles.rules = ["d /var/lib/nix-build 0700 root root - -"];

  # One aggregate budget across daemon workers, rebuild evaluation, GC, and
  # store optimisation. Throttle first, then fail inside this cgroup rather
  # than letting Nix work trigger a host-wide OOM.
  systemd.slices.nix-build.sliceConfig = {
    CPUWeight = 20;
    IOWeight = 20;
    ManagedOOMMemoryPressure = "kill";
  };

  systemd.services = lib.mkMerge [
    (lib.genAttrs ["nix-daemon" "nixos-upgrade" "nix-gc" "nix-optimise"] (_: {
      serviceConfig = confined;
    }))
    {
      # Start this same oneshot unit for manual upgrades: systemd coalesces
      # concurrent starts, including the weekly timer, without a lock script.
      nixos-upgrade.environment.NIX_REMOTE = "daemon";
      nix-gc.serviceConfig = {
        Nice = 19;
        IOSchedulingClass = "idle";
      };
    }
  ];
}
