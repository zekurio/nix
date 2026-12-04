{
  config,
  lib,
  pkgs,
  ...
}: let
  mediaShare = config.services.homelab.mediaShare;
  ensureDataset = name: quota: ''
    if ! zfs list -H -o name ${lib.escapeShellArg name} >/dev/null 2>&1; then
      zfs create -p ${lib.escapeShellArg name}
    fi
    zfs set quota=${lib.escapeShellArg quota} ${lib.escapeShellArg name}
  '';
  ensureUserShareDatasets = lib.concatStringsSep "\n" (lib.mapAttrsToList (_: share: ''
      ${ensureDataset share.dataset share.quota}
      mkdir -p ${lib.escapeShellArg share.path} ${lib.escapeShellArg share.libraryPath}

      # The dataset root mounts as root:root 0755, shadowing the tmpfiles rule
      # (which races the mount). Own it here, after the mount already exists.
      chown ${lib.escapeShellArg "${share.owner}:${share.group}"} \
        ${lib.escapeShellArg share.path} ${lib.escapeShellArg share.libraryPath}
      chmod 0700 ${lib.escapeShellArg share.path} ${lib.escapeShellArg share.libraryPath}
    '')
    mediaShare.userShares);

  ensureDatasetsScript = pkgs.writeShellApplication {
    name = "tank-datasets";
    runtimeInputs = [
      pkgs.coreutils
      config.boot.zfs.package
    ];
    text = ''
      # On the 8 TB mirror, these caps leave about 220 GiB available beyond
      # ZFS's internal reserve even when every dataset reaches its quota.
      # tank/shares already includes its child datasets.
      # Every dataset inherits atime and compression from the pool root.
      zfs set atime=off compression=zstd tank
      ${ensureDataset "tank/media" "6700G"}
      # Large files read sequentially. Applies only to newly written data.
      zfs set recordsize=1M tank/media
      ${ensureDataset "tank/immich" "50G"}
      ${lib.optionalString config.services.homelab.fluxer.enable ''
        ${ensureDataset "tank/fluxer" "100G"}
        # Keep attachment storage on tank; /var/lib/fluxer stays on the SSD
        # for search indexes, queues, and cache state.
        if [ "$(zfs get -H -o value mountpoint tank/fluxer)" != /tank/fluxer ]; then
          zfs set mountpoint=/tank/fluxer tank/fluxer
        fi
        if [ "$(zfs get -H -o value mounted tank/fluxer)" != yes ]; then
          zfs mount tank/fluxer
        fi
        # SeaweedFS reaches this directory through a bind mount (see the
        # Fluxer storage module), whose owner systemd sets for its dynamic
        # user. Keep the parent dataset root-only.
        mkdir -p /tank/fluxer/seaweedfs
        chmod 0700 /tank/fluxer
      ''}
      ${lib.optionalString config.services.homelab.papra.enable ''
        ${ensureDataset "tank/papra" "20G"}
        # The dataset root mounts as root:root 0755, shadowing Papra's
        # tmpfiles rule (which races the mount).
        chown ${lib.escapeShellArg "${config.services.papra.user}:${config.services.papra.group}"} /tank/papra
        chmod 0700 /tank/papra
      ''}
      ${ensureDataset "tank/alloy" "20G"}
      zfs set recordsize=1M tank/alloy
      ${ensureDataset "tank/shares" "50G"}
      ${ensureUserShareDatasets}
    '';
  };
in {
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

  # Automatic ZFS snapshots. tank/media gets none: everything in it can be
  # downloaded again, and the arrs replace releases so often that each
  # snapshot would pin hundreds of gigabytes of replaced files.
  #
  # sanoid fills every period a policy leaves unset from its own defaults
  # (48 hourlies, 90 dailies, 6 monthlies), so each policy sets all three.
  # Snapshots count against the dataset quotas below.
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
    };
    datasets = {
      "tank/immich".useTemplate = ["precious"];
      "tank/fluxer" = lib.mkIf config.services.homelab.fluxer.enable {
        useTemplate = ["precious"];
      };
      "tank/papra" = lib.mkIf config.services.homelab.papra.enable {
        useTemplate = ["precious"];
      };
      "tank/shares" = {
        useTemplate = ["precious"];
        # Cover current and future per-user share datasets.
        recursive = true;
      };
      # A week of dailies, so deleted clips give their space back to the
      # 20G quota within a week.
      "tank/alloy" = {
        hourly = 0;
        daily = 7;
        monthly = 0;
        autosnap = true;
        autoprune = true;
      };
    };
  };

  # Name and schedule snapshots in local time. NixOS runs sanoid in UTC to
  # sidestep DST changes, but sanoid 2.3 corrects for them itself. It ages
  # snapshots by their creation time, so the older UTC names prune normally.
  systemd.services.sanoid.environment.TZ = lib.mkForce config.time.timeZone;

  systemd.services.tank-datasets = {
    description = "Ensure tank ZFS datasets and quotas";
    wantedBy = ["multi-user.target"];
    before = [
      "mediaShare-user-library-acl.service"
    ];
    after = ["zfs-import.target"];
    inherit (config.modules.notify) onFailure;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = lib.getExe ensureDatasetsScript;
    };
  };

  systemd.services.fluxer-seaweedfs = lib.mkIf config.services.homelab.fluxer.enable {
    requires = ["tank-datasets.service"];
    after = ["tank-datasets.service"];
  };

  # Papra's unit lists the documents directory in ReadWritePaths, so it
  # fails to start until the dataset exists.
  systemd.services.papra = lib.mkIf config.services.homelab.papra.enable {
    requires = ["tank-datasets.service"];
    after = ["tank-datasets.service"];
  };

  # Dataset reconciliation reapplies the private 0700 modes, which collapses
  # the named Immich ACL mask. Re-run the ACL service after every dataset-unit
  # restart, including those caused by nixos-rebuild.
  systemd.services.mediaShare-user-library-acl.partOf = ["tank-datasets.service"];
  systemd.services.mediaShare-user-library-acl.requires = ["tank-datasets.service"];
  systemd.services.mediaShare-user-library-acl.after = ["tank-datasets.service"];

  # Immich must only scan after the library permissions have been restored.
  systemd.services.immich-server.partOf = ["tank-datasets.service"];
  systemd.services.immich-server.requires = ["mediaShare-user-library-acl.service"];
  systemd.services.immich-server.after = ["mediaShare-user-library-acl.service"];
  systemd.services.samba-smbd.requires = ["tank-datasets.service"];
  systemd.services.samba-smbd.after = ["tank-datasets.service"];
}
