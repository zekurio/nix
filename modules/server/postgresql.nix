{pkgs, ...}: {
  # Pinned instead of following stateVersion. A major bump moves dataDir
  # and the module would initdb an empty cluster there, so migrate the old
  # one by hand first (docs/postgresql.md). Both servers stay on the same
  # major version so pg_dump and pg_restore work between them.
  #
  # Tuned for a small shared host backed by NVMe, dropping the HDD planner
  # defaults. The hosts size the buffers in their limits.nix.
  services.postgresql = {
    package = pkgs.postgresql_18;
    settings = {
      work_mem = "8MB";
      maintenance_work_mem = "128MB";
      wal_buffers = "16MB";
      checkpoint_completion_target = 0.9;
      random_page_cost = 1.1;
      effective_io_concurrency = 200;
    };
  };

  systemd.services.postgresql.serviceConfig.OOMScoreAdjust = -500;
}
