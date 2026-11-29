{
  # Compressed zram defaults live in modules/nixos/zram.nix; the 16 GiB disko
  # swapfile stays as overflow. The CachyOS kernel enables zswap by default,
  # which would compress pages twice in front of zram.
  boot.kernelParams = ["zswap.enabled=0"];
}
