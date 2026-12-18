{
  # Compressed zram (modules/nixos/zram.nix) sits ahead of this overflow
  # swapfile on the NVMe root so Nix evaluations and spikes never OOM live
  # services on a 4 GiB CX23.
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 4 * 1024;
    }
  ];
}
