{
  lib,
  pkgs,
  ...
}: {
  # Pinned instead of following stateVersion. A major bump moves dataDir
  # and the module would initdb an empty cluster there, so migrate the old
  # one by hand first (README: Upgrade adam's PostgreSQL).
  services.postgresql = {
    package = pkgs.postgresql_18;
    # Tuned for a shared 16 GiB host backed by NVMe (Immich + vchord, Fluxer,
    # Alloy): keep the buffer pool modest while dropping HDD planner defaults.
    settings = {
      shared_buffers = "384MB";
      effective_cache_size = "4GB";
      work_mem = "8MB";
      maintenance_work_mem = "128MB";
      wal_buffers = "16MB";
      checkpoint_completion_target = 0.9;
      random_page_cost = 1.1;
      effective_io_concurrency = 200;
      # Fluxer's pools take up to ~90 connections; 150 leaves comfortable room
      # for Immich and Alloy without per-slot overhead for unused connections.
      max_connections = lib.mkDefault 150;
    };
  };

  systemd.services.postgresql.serviceConfig = {
    OOMScoreAdjust = -500;
    MemoryLow = "256M";
    MemoryHigh = "1G";
    MemoryMax = "1536M";
  };
}
