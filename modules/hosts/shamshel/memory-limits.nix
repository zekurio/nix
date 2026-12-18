{
  config,
  lib,
  ...
}: let
  homelab = config.services.homelab;
  when = name: cfg: lib.mkIf homelab.${name}.enable cfg;
in {
  # Central cgroup memory, CPU, and I/O budget sized for a 4-8 GiB VPS.
  # Keep system-wide oomd off the whole system.slice and opt heavy slices into
  # ManagedOOMMemoryPressure instead.
  systemd.oomd = {
    enable = true;
    enableRootSlice = false;
    enableSystemSlice = false;
    enableUserSlices = false;
  };

  systemd.slices = {
    system-fluxer = when "fluxer" {
      sliceConfig = {
        MemoryHigh = "2G";
        MemoryMax = "3G";
        MemorySwapMax = "1536M";
        ManagedOOMMemoryPressure = "kill";
      };
    };
  };

  systemd.services = {
    caddy = lib.mkIf config.services.caddy.enable {
      serviceConfig = {
        OOMScoreAdjust = -300;
        MemoryMax = "384M";
      };
    };

    # fluxer-nix passes --max-old-space-size-percentage=60/55, which scales to
    # the cgroup MemoryMax once set here instead of the full host RAM.
    fluxer-api = when "fluxer" {
      serviceConfig = {
        MemoryHigh = "640M";
        MemoryMax = "896M";
      };
    };

    fluxer-worker = when "fluxer" {
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "640M";
        Nice = 5;
        IOWeight = 50;
      };
    };
  };
}
