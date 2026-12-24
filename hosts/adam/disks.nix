{
  inputs,
  pkgs,
  ...
}: {
  imports = [inputs.disko.nixosModules.disko];

  disko.devices = {
    disk = {
      # Disko labels the partitions disk-<name>-<partition> and mounts them by
      # those labels. "main" labelled the old 850 EVO, so a new name lets
      # both disks sit in adam during the move without a label clash.
      system = {
        type = "disk";
        device = "/dev/disk/by-id/nvme-CT1000P3PSSD8_2322E6DD1319_1";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              size = "512M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = ["fmask=0077" "dmask=0077"];
              };
            };
            root = {
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
              };
            };
          };
        };
      };
    };
  };

  # Overflow behind the compressed zram from modules/nixos/zram.nix. adam's
  # stock kernel leaves zswap off, so pages are never compressed twice.
  # Keep the existing ext4 swapfile size: resizing active swap would force its
  # contents back into a busy 16 GiB host.
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024;
    }
  ];

  environment.systemPackages = [pkgs.smartmontools];

  services.smartd = {
    enable = true;
    # Also monitor the system SSD and newly connected drives.
    autodetect = true;
    # `-a` without its `-t`, which logged every normalized attribute change
    # (temperatures, the IronWolf's drifting Raw_Read_Error_Rate) every 30
    # minutes; none of that is ever notified. `-M daily` repeats an alert
    # until the problem is gone instead of sending it once per boot.
    defaults.monitored = "-H -f -l error -l selftest -C 197 -U 198 -W 0,45,55 -M daily";
    # The flash drives run hotter than the HDDs; NVMe skips the ATA-only checks.
    defaults.autodetected = "-H -f -l error -l selftest -C 197 -U 198 -W 0,60,70 -M daily";
    # The extended tests stay clear of the monthly scrub in zfs.nix.
    devices = [
      {
        device = "/dev/disk/by-id/ata-WDC_WD80EFPX-68C4ZN0_WD-RD3KAA5G";
        options = "-s (S/../../6/03|L/../10/./01)";
      }
      {
        device = "/dev/disk/by-id/ata-ST8000VN004-3CP101_WWZBKNQN";
        options = "-s (S/../../7/03|L/../17/./01)";
      }
    ];
  };
}
