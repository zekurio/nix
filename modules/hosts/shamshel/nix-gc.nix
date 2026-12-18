{
  # Keep the 40-80 GB VPS NVMe tidy between weekly auto-upgrades.
  nix.gc = {
    dates = "daily";
    options = "--delete-older-than 3d";
  };

  nix.settings = {
    min-free = 5 * 1024 * 1024 * 1024;
    max-free = 15 * 1024 * 1024 * 1024;
  };
}
