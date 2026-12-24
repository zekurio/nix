# The `tank` mirror. Services declare their datasets, quotas and snapshots in
# services.homelab.datasets (modules/homelab/datasets.nix).
{pkgs, ...}: {
  boot = {
    supportedFilesystems = ["zfs"];
    # OpenZFS defaults ARC max to almost all RAM on Linux. Cap it at 2 GiB on
    # this 16 GiB host so media reads cannot evict homelab services into swap.
    kernelParams = [
      "zfs.zfs_arc_min=536870912"
      "zfs.zfs_arc_max=2147483648"
    ];
    zfs = {
      extraPools = ["tank"];
      forceImportRoot = false;
    };
  };

  networking.hostId = "eab7e93e";

  environment.systemPackages = [pkgs.zfs];

  # Clear of both disks' monthly extended tests in disks.nix.
  services.zfs.autoScrub = {
    enable = true;
    pools = ["tank"];
    interval = "*-*-24 01:00:00";
  };
}
