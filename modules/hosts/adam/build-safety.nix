{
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
  };

  systemd.tmpfiles.rules = ["d /var/lib/nix-build 0700 root root - -"];

  # One aggregate budget across daemon workers, rebuild evaluation, GC, and
  # store optimisation. Throttle first, then fail inside this cgroup rather
  # than letting Nix work trigger a host-wide OOM.
  systemd.slices.nix-build.sliceConfig = {
    MemoryHigh = "3G";
    MemoryMax = "4G";
    MemorySwapMax = "4G";
    CPUQuota = "200%";
    CPUWeight = 20;
    IOWeight = 20;
    ManagedOOMMemoryPressure = "kill";
  };

  systemd.services = {
    nix-daemon.serviceConfig = {
      Slice = "nix-build.slice";
      OOMScoreAdjust = 500;
    };

    # Start this same oneshot unit for manual upgrades: systemd coalesces
    # concurrent starts, including the weekly timer, without a lock script.
    nixos-upgrade = {
      environment.NIX_REMOTE = "daemon";
      serviceConfig = {
        Slice = "nix-build.slice";
        OOMScoreAdjust = 500;
      };
    };

    nix-gc.serviceConfig = {
      Slice = "nix-build.slice";
      Nice = 19;
      IOSchedulingClass = "idle";
      OOMScoreAdjust = 500;
    };

    nix-optimise.serviceConfig = {
      Slice = "nix-build.slice";
      OOMScoreAdjust = 500;
    };
  };
}
