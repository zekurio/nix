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

  # Sanoid grants and revokes ZFS permissions on every run, even if it
  # skips the snapshot. Take the last one at bedtime and resume at 08:00.
  services.sanoid.interval = "*-*-* 08..22:00:00";

  # tank has no SSDs. The system NVMe uses fstrim instead.
  services.zfs.trim.enable = false;

  # Leave the seven-hour scrub room to finish before quiet hours.
  services.zfs.autoScrub = {
    enable = true;
    pools = ["tank"];
    interval = "*-*-24 08:30:00";
    randomizedDelaySec = "30min";
  };
}
