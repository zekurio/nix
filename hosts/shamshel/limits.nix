# How the services divide a 4-8 GiB VPS with a 40-80 GB disk.
{
  # Nix work: see modules/server/nix-build.nix.
  systemd.slices.nix-build.sliceConfig = {
    MemoryHigh = "1536M";
    MemoryMax = "2560M";
    MemorySwapMax = "3G";
    CPUQuota = "150%";
  };
  nix.settings = {
    min-free = 5 * 1024 * 1024 * 1024;
    max-free = 15 * 1024 * 1024 * 1024;
  };

  services.postgresql.settings = {
    shared_buffers = "256MB";
    effective_cache_size = "2GB";
    # Fluxer's pools take up to ~90 connections; 120 leaves headroom for
    # future services without excessive per-slot overhead.
    max_connections = 120;
  };
  systemd.services.postgresql.serviceConfig = {
    MemoryLow = "192M";
    MemoryHigh = "768M";
    MemoryMax = "1G";
  };

  systemd.services.caddy.serviceConfig.MemoryMax = "384M";

  systemd.slices.system-fluxer.sliceConfig = {
    MemoryHigh = "2G";
    MemoryMax = "3G";
    MemorySwapMax = "1536M";
    ManagedOOMMemoryPressure = "kill";
  };
  # fluxer-nix passes --max-old-space-size-percentage=60/55, which scales to
  # the cgroup MemoryMax once set here instead of the full host RAM.
  systemd.services.fluxer-api.serviceConfig = {
    MemoryHigh = "640M";
    MemoryMax = "896M";
  };
  systemd.services.fluxer-worker.serviceConfig = {
    MemoryHigh = "384M";
    MemoryMax = "640M";
    Nice = 5;
    IOWeight = 50;
  };
}
