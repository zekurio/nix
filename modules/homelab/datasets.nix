# ZFS datasets on adam's `tank` pool. A service declares its own dataset, and
# this module creates it, sets its quota and schedules its snapshots.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.datasets;

  ensureDatasets = pkgs.writeShellApplication {
    name = "tank-datasets";
    runtimeInputs = [
      pkgs.coreutils
      config.boot.zfs.package
    ];
    text = ''
      ensure() {
        if ! zfs list -H -o name "$1" >/dev/null 2>&1; then
          zfs create -p "$1"
        fi
        zfs set quota="$2" "$1"
      }

      # Every dataset inherits atime and compression from the pool root.
      zfs set atime=off compression=zstd tank

      ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: dataset: ''
          ensure tank/${name} ${dataset.quota}
          ${lib.optionalString (dataset.recordsize != null) "zfs set recordsize=${dataset.recordsize} tank/${name}"}
          ${dataset.setup}
        '')
        cfg)}
    '';
  };
in {
  options.services.homelab.datasets = lib.mkOption {
    default = {};
    description = "Datasets to create below tank, mounted at /tank/<name>.";
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        quota = lib.mkOption {
          type = lib.types.str;
          description = "Ceiling for the dataset and its snapshots, not a reservation.";
        };
        recordsize = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Record size; 1M suits large files read sequentially. Applies only to newly written data.";
        };
        snapshots = lib.mkOption {
          type = lib.types.nullOr (lib.types.enum ["precious" "week"]);
          default = null;
          description = "Snapshot policy, one of the sanoid templates below.";
        };
        setup = lib.mkOption {
          type = lib.types.lines;
          default = "";
          description = ''
            Shell commands that prepare the mounted dataset. Its root mounts as
            root:root 0755, which shadows any tmpfiles rule for the directory.
          '';
        };
        requiredBy = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Services that must not start before the dataset exists.";
        };
      };
    });
  };

  config = lib.mkIf (cfg != {}) {
    systemd.services = lib.mkMerge ([
        {
          tank-datasets = {
            description = "Ensure tank ZFS datasets and quotas";
            wantedBy = ["multi-user.target"];
            after = ["zfs-import.target"];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStart = lib.getExe ensureDatasets;
            };
          };
          # Name and schedule snapshots in local time. NixOS runs sanoid in
          # UTC to sidestep DST changes, but sanoid 2.3 corrects for them
          # itself. It ages snapshots by their creation time, so the older UTC
          # names prune normally.
          sanoid.environment.TZ = lib.mkForce config.time.timeZone;
        }
      ]
      ++ map (name: {
        ${name} = {
          requires = ["tank-datasets.service"];
          after = ["tank-datasets.service"];
        };
      }) (lib.concatMap (dataset: dataset.requiredBy) (lib.attrValues cfg)));

    # sanoid fills every period a policy leaves unset from its own defaults
    # (48 hourlies, 90 dailies, 6 monthlies), so each policy sets all three.
    services.sanoid = {
      enable = true;
      templates = {
        precious = {
          hourly = 24;
          daily = 30;
          monthly = 6;
          autosnap = true;
          autoprune = true;
        };
        # Deleted files give their space back to the quota within a week.
        week = {
          hourly = 0;
          daily = 7;
          monthly = 0;
          autosnap = true;
          autoprune = true;
        };
      };
      datasets =
        lib.mapAttrs' (name: dataset: lib.nameValuePair "tank/${name}" {useTemplate = [dataset.snapshots];})
        (lib.filterAttrs (_: dataset: dataset.snapshots != null) cfg);
    };
  };
}
