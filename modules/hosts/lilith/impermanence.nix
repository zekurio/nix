{
  config,
  inputs,
  lib,
  utils,
  ...
}: let
  root = config.fileSystems."/";
  wipeRoot = root.fsType == "btrfs" && lib.elem "subvol=@" root.options;
in {
  imports = [inputs.preservation.nixosModules.preservation];

  # Rotate `@` into `old_roots/<mtime>` on every boot and keep the 3 most recent
  # previous roots, including unlisted files under /home, for recovery.
  boot.initrd.systemd.services.wipe-root = lib.mkIf wipeRoot {
    description = "Rotate Btrfs root subvolume for impermanence";
    wantedBy = ["initrd.target"];
    requires = ["${utils.escapeSystemdPath root.device}.device"];
    after = [
      "initrd-root-device.target"
      "${utils.escapeSystemdPath root.device}.device"
    ];
    before = ["sysroot.mount"];
    unitConfig.DefaultDependencies = "no";
    serviceConfig.Type = "oneshot";
    script = ''
      set -euo pipefail

      mkdir -p /wipe
      mount -t btrfs -o subvolid=5 ${lib.escapeShellArg root.device} /wipe
      trap 'umount /wipe' EXIT

      mkdir -p /wipe/old_roots
      if [ -e /wipe/@ ]; then
        ts="$(stat -c %Y /wipe/@)"
        while [ -e "/wipe/old_roots/$ts" ]; do
          ts=$((ts + 1))
        done
        mv /wipe/@ "/wipe/old_roots/$ts"
      fi

      # -R deletes nested subvolumes auto-created by systemd under `@`
      # (tmp, var/tmp, srv, var/lib/portables, var/lib/machines).
      for old in $(ls -1 /wipe/old_roots | sort -n | head -n -3); do
        btrfs subvolume delete -R "/wipe/old_roots/$old"
      done

      # Keep temporary files out of the three retained roots.
      if [ -e /wipe/@tmp ]; then
        btrfs subvolume delete -R /wipe/@tmp
      fi
      btrfs subvolume create /wipe/@tmp
      chmod 1777 /wipe/@tmp

      btrfs subvolume create /wipe/@
      if [ ! -e /wipe/@persist ]; then
        btrfs subvolume create /wipe/@persist
      fi
    '';
  };

  preservation = {
    enable = true;

    preserveAt."/persist" = {
      commonMountOptions = [
        "x-gvfs-hide"
        "x-gdu.hide"
      ];

      files = [
        {
          file = "/etc/machine-id";
          inInitrd = true;
        }
        {
          file = "/var/lib/systemd/random-seed";
          how = "symlink";
          inInitrd = true;
          configureParent = true;
        }
        # Match modules/nixos/ssh/default.nix hostKeys. Symlinking preserves
        # private key permissions on /persist and lets sshd-keygen follow
        # dangling symlinks on a fresh install.
        {
          file = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
          how = "symlink";
          configureParent = true;
        }
        {
          file = "/etc/ssh/ssh_host_mldsa44_ed25519_key.pub";
          how = "symlink";
          configureParent = true;
        }
        {
          file = "/etc/ssh/ssh_host_ed25519_key";
          how = "symlink";
          configureParent = true;
        }
        {
          file = "/etc/ssh/ssh_host_ed25519_key.pub";
          how = "symlink";
          configureParent = true;
        }
      ];

      directories = [
        # Mounted in initrd so NixOS's stage-2 activation sees existing
        # uid/gid allocations before systemd starts.
        {
          directory = "/var/lib/nixos";
          inInitrd = true;
        }
        "/var/log"
        "/var/lib/sbctl"
        {
          directory = "/var/lib/t3code-tunnel";
          mode = "0700";
        }
        {
          directory = "/var/lib/bluetooth";
          mode = "0700";
        }
        "/var/lib/NetworkManager"
        {
          directory = "/etc/NetworkManager/system-connections";
          mode = "0700";
        }
        "/etc/mullvad-vpn"
        "/etc/lact"
        "/etc/coolercontrol"
        {
          directory = "/var/lib/coolercontrol";
          mode = "0711";
        }
        "/var/lib/OpenRGB"
        "/var/lib/cups"
        {
          directory = "/var/lib/dms-greeter";
          user = "dms-greeter";
          group = "dms-greeter";
          mode = "0750";
        }
        {
          directory = "/var/lib/fwupd";
          user = "fwupd-refresh";
          group = "fwupd-refresh";
        }
        {
          directory = "/var/lib/colord";
          user = "colord";
          group = "colord";
        }
        {
          directory = "/var/lib/AccountsService";
          mode = "0775";
        }
        "/var/lib/power-profiles-daemon"
        "/var/lib/btrfs"
        "/var/lib/systemd/coredump"
        "/var/lib/systemd/rfkill"
        "/var/lib/systemd/timers"
      ];
    };
  };

  # Bind-mounted /etc/machine-id is already persistent; systemd-machine-id-commit
  # fails when trying to commit over a bind mount.
  systemd.suppressedSystemUnits = ["systemd-machine-id-commit.service"];
}
