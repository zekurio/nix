{
  lib,
  pkgs,
  ...
}: {
  # Pinned to match adam so pg_dump/pg_restore migration stays on the same
  # major version and upgrades never initdb an empty cluster (docs/postgresql.md).
  services.postgresql = {
    package = pkgs.postgresql_18;
    # Tuned for a 4-8 GiB NVMe VPS running Fluxer.
    settings = {
      shared_buffers = "256MB";
      effective_cache_size = "2GB";
      work_mem = "8MB";
      maintenance_work_mem = "128MB";
      wal_buffers = "16MB";
      checkpoint_completion_target = 0.9;
      random_page_cost = 1.1;
      effective_io_concurrency = 200;
      # Fluxer's pools take up to ~90 connections; 120 leaves headroom for
      # future services without excessive per-slot overhead.
      max_connections = lib.mkDefault 120;
    };
  };

  services.postgresqlBackup = {
    enable = true;
    backupAll = true;
    compression = "zstd";
    startAt = "*-*-* 04:00:00";
  };

  systemd.services.postgresql.serviceConfig = {
    OOMScoreAdjust = -500;
    MemoryLow = "192M";
    MemoryHigh = "768M";
    MemoryMax = "1G";
  };
}
