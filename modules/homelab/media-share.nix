{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.mediaShare;

  shareDirMode = "2775";
  shareFileMode = "0664";

  # Top-level disjoint roots for recursive normalization so nested download
  # directories are walked once instead of three times per run.
  walkRoots = [
    "/tank/media/music"
    "/tank/media/shows"
    "/tank/media/anime"
    "/tank/media/movies"
    cfg.downloadsRoot
  ];

  mediaDirs =
    walkRoots
    ++ [
      "${cfg.downloadsRoot}/complete"
      "${cfg.downloadsRoot}/complete/manual"
      "${cfg.downloadsRoot}/complete/radarr"
      "${cfg.downloadsRoot}/complete/sonarr"
      "${cfg.downloadsRoot}/incomplete"
    ];

  # Create root dirs as setgid + group-writable
  directoryRules = map (dir: "d ${dir} ${shareDirMode} ${cfg.user} ${cfg.group} -") mediaDirs;

  # Ensure the share group gets rwx and new files/dirs inherit it via default ACL.
  aclRules = lib.flatten (
    map (dir: [
      "a+ ${dir} - - - - g:${cfg.group}:rwx"
      "A+ ${dir} - - - - g:${cfg.group}:rwx"
      "a+ ${dir} - - - - m::rwx"
      "A+ ${dir} - - - - m::rwx"
    ])
    mediaDirs
  );

  normalizeTreeScript = pkgs.writeShellApplication {
    name = "media-share-normalize-tree";
    runtimeInputs = [
      pkgs.acl
      pkgs.coreutils
      pkgs.findutils
    ];
    text = ''
      roots=(${lib.concatStringsSep " " (map lib.escapeShellArg walkRoots)})
      managedDirs=(${lib.concatStringsSep " " (map lib.escapeShellArg mediaDirs)})
      activeDownloadPrune=(
        -path ${lib.escapeShellArg "${cfg.downloadsRoot}/incomplete/*"}
        -o
        -name '_UNPACK_*'
      )

      # Keep managed roots owned by the shared service account without stealing
      # ownership from active downloader/importer work files.
      for d in "''${managedDirs[@]}"; do
        [ -d "$d" ] || continue
        if [ "$(stat -c %U:%G "$d")" != ${lib.escapeShellArg "${cfg.user}:${cfg.group}"} ]; then
          chown ${lib.escapeShellArg "${cfg.user}:${cfg.group}"} "$d"
        fi
      done

      for d in "''${roots[@]}"; do
        [ -d "$d" ] || continue

        # Every chmod emits IN_ATTRIB even when the mode is unchanged, so only
        # touch entries that drifted. setfacl already skips no-op writes.
        # Files get explicit rw- rather than rwX because inherited default ACLs
        # carry x, which makes rwX restore the mask chmod just lowered.
        find "$d" -ignore_readdir_race \( "''${activeDownloadPrune[@]}" \) -prune \
          -o -type d ! -perm ${shareDirMode} -exec chmod ${shareDirMode} {} +
        find "$d" -ignore_readdir_race \( "''${activeDownloadPrune[@]}" \) -prune \
          -o -type d -exec setfacl \
          -m g:${lib.escapeShellArg cfg.group}:rwx,m::rwx,d:g:${lib.escapeShellArg cfg.group}:rwx,d:m::rwx {} +

        find "$d" -ignore_readdir_race \( "''${activeDownloadPrune[@]}" \) -prune \
          -o -type f ! -perm ${shareFileMode} -exec chmod ${shareFileMode} {} +
        find "$d" -ignore_readdir_race \( "''${activeDownloadPrune[@]}" \) -prune \
          -o -type f -exec setfacl \
          -m g:${lib.escapeShellArg cfg.group}:rw-,m::rw- {} +
      done
    '';
  };
in {
  options.services.homelab.mediaShare =
    {
      enable = lib.mkEnableOption "Shared system account and directory management for homelab media workloads";
    }
    # What the services working on the media tree need to know about it.
    // lib.mapAttrs (_: option: lib.mkOption (option // {type = lib.types.str;})) {
      user = {
        default = "share";
        description = "Shared service account owning the media tree.";
      };
      group = {
        default = "share";
        description = "Shared group granting media services write access to the media tree.";
      };
      umask = {
        default = "0002";
        description = "UMask for services writing into the shared media tree (keeps files group-writable).";
      };
      downloadsRoot = {
        default = "/var/lib/downloads";
        description = "Root directory for the shared download and import tree used by Usenet automation.";
      };
    };

  config = lib.mkIf cfg.enable {
    # No snapshots: everything in it can be downloaded again, and the arrs
    # replace releases so often that each snapshot would pin hundreds of
    # gigabytes of replaced files.
    services.homelab.datasets.media = {
      quota = "6700G";
      recordsize = "1M";
    };

    users.groups.${cfg.group}.gid = 950;
    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;
      home = "/var/lib/share";
      createHome = true;
      description = "Shared service account for media automation";
      uid = 950;
      extraGroups = [
        "video"
        "render"
      ];
    };
    users.users.zekurio.extraGroups = [cfg.group];

    systemd.tmpfiles.rules = directoryRules ++ aclRules;

    # Safety-net sweep for tools that create 755/644 files despite UMask/ACLs.
    # Every service writing here already sets UMask 0002 and inherits default
    # ACLs, so a daily idle-priority pass avoids churning ZFS ARC and HDDs.
    systemd.services.mediaShare-fixperms = {
      description = "Normalize media share permissions and ACLs";
      after = ["local-fs.target" "zfs-mount.service"];
      unitConfig.RequiresMountsFor = walkRoots;
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe normalizeTreeScript;
        Nice = 19;
        CPUSchedulingPolicy = "idle";
        IOSchedulingClass = "idle";
      };
    };

    systemd.timers.mediaShare-fixperms = {
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = "daily";
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };
  };
}
