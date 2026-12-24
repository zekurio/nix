# How the shared services divide adam's 16 GiB of RAM and its SSD. Every
# homelab service sets its own limits in its module.
{
  # Nix work: see modules/server/nix-build.nix.
  systemd.slices.nix-build.sliceConfig = {
    MemoryHigh = "3G";
    MemoryMax = "4G";
    MemorySwapMax = "4G";
    CPUQuota = "200%";
  };

  # A build that drops below min-free collects garbage until max-free is
  # available, instead of filling the SSD between the daily runs.
  nix.settings = {
    min-free = 10 * 1024 * 1024 * 1024;
    max-free = 40 * 1024 * 1024 * 1024;
  };

  # Keep the buffer pool modest beside Immich with vchord and Funkbild.
  services.postgresql.settings = {
    shared_buffers = "384MB";
    effective_cache_size = "4GB";
    max_connections = 100;
  };
  systemd.services.postgresql.serviceConfig = {
    MemoryLow = "256M";
    MemoryHigh = "1G";
    MemoryMax = "1536M";
  };

  systemd.services.caddy.serviceConfig.MemoryMax = "512M";
}
