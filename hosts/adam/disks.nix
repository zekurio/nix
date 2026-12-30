{
  inputs,
  lib,
  pkgs,
  ...
}: let
  # The WD estimates 758 minutes for a long test. Start at 08:00 to
  # finish before spindown, on different days from the scrub in zfs.nix.
  tank = [
    {
      device = "/dev/disk/by-id/ata-WDC_WD80EFPX-68C4ZN0_WD-RD3KAA5G";
      options = "-n standby -s (S/../../6/10|L/../10/./08)";
    }
    {
      device = "/dev/disk/by-id/ata-ST8000VN004-3CP101_WWZBKNQN";
      options = "-n standby -s (S/../../7/10|L/../17/./08)";
    }
  ];
in {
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
    devices = tank;
  };

  # CoolerControl takes the higher of CPU temperature and this file sensor
  # in millidegrees. 60 C holds the intake at 30% or higher while awake.
  systemd.tmpfiles.rules = ["f /run/tank-intake 0644 root root - 60000"];

  # hd-idle watches kernel I/O counters. Stopping it in the morning leaves
  # no drive firmware timers behind and doesn't force a spin-up.
  systemd.timers.tank-quiet = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "22:00";
      OnBootSec = "1min";
      Persistent = true;
    };
  };

  systemd.services.tank-quiet = {
    description = "Sleep idle tank disks and lower the intake floor overnight";
    after = ["zfs-import.target"];
    path = [pkgs.hd-idle pkgs.smartmontools];
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = "1min";
    };
    script = ''
      quiet_hours() { [[ $(date +%H) =~ ^(22|23|0[0-7])$ ]]; }
      quiet_hours || exit 0

      disks=(${lib.escapeShellArgs (map (d: d.device) tank)})
      args=(-i 0 -c ata -s 1)
      for disk in "''${disks[@]}"; do
        args+=(-a "$disk" -i 1200)
      done

      # Only the explicit standby exit code counts. An unsupported power
      # check (98), a missing disk or any other error keeps normal airflow.
      asleep() {
        local disk status
        for disk in "''${disks[@]}"; do
          status=0
          smartctl -d ata -n standby,99,98 "$disk" >/dev/null || status=$?
          [[ $status == 99 ]] || return 1
        done
      }

      # systemd stops hd-idle with the rest of the service at loop exit.
      hd-idle "''${args[@]}" &
      pid=$!
      while quiet_hours; do
        kill -0 "$pid"
        floor=60000
        if asleep; then floor=0; fi
        if [[ $(< /run/tank-intake) != "$floor" ]]; then
          echo "$floor" > /run/tank-intake.tmp
          mv /run/tank-intake.tmp /run/tank-intake
        fi
        sleep 30
      done
    '';
    postStop = ''
      echo 60000 > /run/tank-intake.tmp
      mv /run/tank-intake.tmp /run/tank-intake
    '';
  };

  # The media permission sweep reads the whole tree even when nothing changed.
  systemd.timers.mediaShare-fixperms.timerConfig.OnCalendar = lib.mkForce "08:15";
}
