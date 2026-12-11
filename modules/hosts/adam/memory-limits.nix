{
  config,
  lib,
  ...
}: let
  homelab = config.services.homelab;
  when = name: cfg: lib.mkIf homelab.${name}.enable cfg;
in {
  # Central cgroup memory, CPU, and I/O budget for adam's 16 GiB RAM.
  # Keep system-wide oomd off the whole system.slice and opt individual
  # heavy slices/services into ManagedOOMMemoryPressure instead.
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
        MemorySwapMax = "1G";
        ManagedOOMMemoryPressure = "kill";
      };
    };

    system-immich = when "immich" {
      sliceConfig = {
        MemoryHigh = "2G";
        MemoryMax = "3G";
        MemorySwapMax = "1G";
        ManagedOOMMemoryPressure = "kill";
      };
    };
  };

  systemd.services = {
    # Core ingress and auth stay protected from OOM kills.
    caddy = lib.mkIf config.services.caddy.enable {
      serviceConfig = {
        OOMScoreAdjust = -300;
        MemoryMax = "512M";
      };
    };

    pocket-id = when "pocket-id" {
      serviceConfig = {
        OOMScoreAdjust = -200;
        MemoryMax = "256M";
      };
    };

    # fluxer-nix passes --max-old-space-size-percentage=60/55, which scales to
    # the cgroup MemoryMax once set here instead of the full 16 GiB host.
    fluxer-api = when "fluxer" {
      serviceConfig = {
        MemoryHigh = "768M";
        MemoryMax = "1G";
      };
    };

    fluxer-worker = when "fluxer" {
      serviceConfig = {
        MemoryHigh = "512M";
        MemoryMax = "768M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    fluxer-seaweedfs = when "fluxer" {
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "512M";
        IOWeight = 50;
      };
    };

    immich-server = when "immich" {
      serviceConfig = {
        MemoryHigh = "1G";
        MemoryMax = "1536M";
      };
    };

    immich-machine-learning = when "immich" {
      serviceConfig = {
        MemoryHigh = "1536M";
        MemoryMax = "2G";
        Nice = 10;
        CPUWeight = 20;
        IOWeight = 20;
      };
    };

    # Background batch workloads yield CPU and disk I/O to live playback,
    # voice, and interactive sessions.
    anvil = when "anvil" {
      serviceConfig = {
        MemoryHigh = "1536M";
        MemoryMax = "2G";
        Nice = 15;
        IOSchedulingClass = "idle";
        CPUWeight = 15;
        IOWeight = 15;
      };
    };

    sabnzbd = when "sabnzbd" {
      serviceConfig = {
        MemoryHigh = "1G";
        MemoryMax = "1536M";
        Nice = 15;
        IOSchedulingClass = "idle";
        CPUWeight = 20;
        IOWeight = 20;
      };
    };

    aurral = when "aurral" {
      serviceConfig = {
        MemoryHigh = "1G";
        MemoryMax = "1536M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    sonarr = when "sonarr" {
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "640M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    radarr = when "radarr" {
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "640M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    prowlarr = when "prowlarr" {
      serviceConfig = {
        MemoryHigh = "256M";
        MemoryMax = "384M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    slskd = when "slskd" {
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "640M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    silo = when "silo" {
      serviceConfig = {
        MemoryHigh = "1536M";
        MemoryMax = "2G";
      };
    };

    redis-silo = when "silo" {
      serviceConfig = {
        MemoryHigh = "192M";
        MemoryMax = "256M";
      };
    };

    alloy-server = when "alloy" {
      serviceConfig = {
        MemoryHigh = "512M";
        MemoryMax = "1G";
        Nice = 5;
        IOWeight = 50;
      };
    };

    alloy-next = when "alloy-next" {
      serviceConfig = {
        MemoryHigh = "512M";
        MemoryMax = "1G";
        Nice = 5;
        IOWeight = 50;
      };
    };

    # The loaded model takes about 1.1G; it is dropped after five idle minutes.
    alloy-next-ml = when "alloy-next" {
      serviceConfig = {
        MemoryHigh = "1536M";
        MemoryMax = "2G";
        Nice = 10;
        IOWeight = 50;
      };
    };

    blitzcrank = when "blitzcrank" {
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "768M";
      };
    };

    blitzcrank-mcp = when "blitzcrank-mcp" {
      serviceConfig = {
        MemoryHigh = "384M";
        MemoryMax = "768M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    # OCR runs tesseract in-process during uploads.
    papra = when "papra" {
      serviceConfig = {
        MemoryHigh = "512M";
        MemoryMax = "1G";
      };
    };

    orianna = when "orianna" {
      serviceConfig = {
        MemoryHigh = "256M";
        MemoryMax = "512M";
      };
    };

    syncthing = when "syncthing" {
      serviceConfig = {
        MemoryHigh = "256M";
        MemoryMax = "512M";
        Nice = 5;
        IOWeight = 50;
      };
    };

    # Keep agent builds below interactive media and ingress when contending.
    t3code = when "t3code" {
      serviceConfig = {
        CPUWeight = 50;
        IOWeight = 50;
      };
    };
  };
}
