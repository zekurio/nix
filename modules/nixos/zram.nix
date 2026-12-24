{
  # Compressed swap in RAM ahead of any disk swapfile, avoiding disk reads
  # for cold pages.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
    priority = 100;
  };

  boot.kernel.sysctl = {
    # Reclaim cold anonymous pages into zram early so hot page cache stays
    # resident.
    "vm.swappiness" = 150;
    # zram has no seek penalty; reading 8 pages per fault (default 3) wastes
    # CPU decompressing unused neighbors.
    "vm.page-cluster" = 0;
    # Avoid latency spikes from aggressive watermark boosts and keep ~1.25%
    # free headroom so kswapd reclaims smoothly before direct-reclaim stalls.
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
  };
}
