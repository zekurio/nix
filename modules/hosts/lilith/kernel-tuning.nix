{
  boot.kernel.sysctl = {
    # Stops periodic NMIs across all 16 threads and frees one hardware PMU
    # counter per core while keeping softlockup detection active.
    "kernel.nmi_watchdog" = 0;
    # The kernel's percentage defaults (10% / 20%) allow 3 to 6 GiB of dirty
    # pages to accumulate on 32 GiB RAM before flushing in bursts. Fixed byte
    # caps keep NVMe/Btrfs writeback smooth during downloads and builds.
    "vm.dirty_background_bytes" = 67108864;
    "vm.dirty_bytes" = 268435456;
  };

  # Raise the default 8 MiB memlock cap for audio, Wine/Proton, and emulators.
  # Apps launched from DMS run inside the systemd user manager, which ignores
  # pam_limits, so set both.
  security.pam.loginLimits = [
    {
      domain = "@wheel";
      item = "memlock";
      type = "-";
      value = "unlimited";
    }
  ];
  systemd.user.settings.Manager.DefaultLimitMEMLOCK = "infinity";
}
