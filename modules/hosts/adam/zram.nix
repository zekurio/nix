{
  # Compressed zram (modules/nixos/zram.nix) sits ahead of this overflow
  # swapfile on the NVMe SSD. adam's stock kernel leaves zswap off, so pages
  # are never compressed twice.
  # Keep the existing ext4 swapfile size: resizing active swap would force its
  # contents back into a busy 16 GiB host.
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024;
    }
  ];
}
