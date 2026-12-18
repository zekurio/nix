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

  # Keep Nix evaluations, GC, and store optimisation from starving Fluxer or
  # PostgreSQL on a 4-8 GiB VPS.
  systemd.slices.nix-build.sliceConfig = {
    MemoryHigh = "1536M";
    MemoryMax = "2560M";
    MemorySwapMax = "3G";
    CPUQuota = "150%";
    CPUWeight = 20;
    IOWeight = 20;
    ManagedOOMMemoryPressure = "kill";
  };

  systemd.services = {
    nix-daemon.serviceConfig = {
      Slice = "nix-build.slice";
      OOMScoreAdjust = 500;
    };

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
