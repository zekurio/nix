{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.mediaShare;

  shareUser = cfg.user;
  shareGroup = cfg.group;
  shareUid = 950;
  shareGid = 950;
  shareDirMode = "2775";
  shareFileMode = "0664";
  usenetDownloadsDir = cfg.downloadsRoot;

  # Top-level disjoint roots for recursive normalization so nested download
  # directories are walked once instead of three times per run.
  walkRoots = [
    cfg.musicDir
    "/tank/media/shows"
    "/tank/media/anime"
    "/tank/media/movies"
    usenetDownloadsDir
  ];

  mediaDirs =
    walkRoots
    ++ [
      "${usenetDownloadsDir}/complete"
      "${usenetDownloadsDir}/complete/aurral"
      "${usenetDownloadsDir}/complete/manual"
      "${usenetDownloadsDir}/complete/radarr"
      "${usenetDownloadsDir}/complete/sonarr"
      "${usenetDownloadsDir}/complete/slskd"
      "${usenetDownloadsDir}/converted"
      "${usenetDownloadsDir}/converted/radarr"
      "${usenetDownloadsDir}/converted/sonarr"
      "${usenetDownloadsDir}/incomplete"
      "${usenetDownloadsDir}/incomplete/slskd"
    ];

  # Create root dirs as setgid + group-writable
  directoryRules = map (dir: "d ${dir} ${shareDirMode} ${shareUser} ${shareGroup} -") mediaDirs;

  # Ensure the share group gets rwx and new files/dirs inherit it via default ACL.
  aclRules = lib.flatten (
    map (dir: [
      "a+ ${dir} - - - - g:${shareGroup}:rwx"
      "A+ ${dir} - - - - g:${shareGroup}:rwx"
      "a+ ${dir} - - - - m::rwx"
      "A+ ${dir} - - - - m::rwx"
    ])
    mediaDirs
  );

  fixExisting = cfg.fixExistingTrees;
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
        -path ${lib.escapeShellArg "${usenetDownloadsDir}/incomplete/*"}
        -o
        -name '_UNPACK_*'
      )

      # Keep managed roots owned by the shared service account without stealing
      # ownership from active downloader/importer work files.
      for d in "''${managedDirs[@]}"; do
        [ -d "$d" ] || continue
        if [ "$(stat -c %U:%G "$d")" != ${lib.escapeShellArg "${shareUser}:${shareGroup}"} ]; then
          chown ${lib.escapeShellArg "${shareUser}:${shareGroup}"} "$d"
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
          -m g:${lib.escapeShellArg shareGroup}:rwx,m::rwx,d:g:${lib.escapeShellArg shareGroup}:rwx,d:m::rwx {} +

        find "$d" -ignore_readdir_race \( "''${activeDownloadPrune[@]}" \) -prune \
          -o -type f ! -perm ${shareFileMode} -exec chmod ${shareFileMode} {} +
        find "$d" -ignore_readdir_race \( "''${activeDownloadPrune[@]}" \) -prune \
          -o -type f -exec setfacl \
          -m g:${lib.escapeShellArg shareGroup}:rw-,m::rw- {} +
      done
    '';
  };
in {
  options.services.homelab.mediaShare = {
    enable = lib.mkEnableOption "Shared system account and directory management for homelab media workloads";

    user = lib.mkOption {
      type = lib.types.str;
      default = "share";
      description = "Shared service account owning the media tree.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "share";
      description = "Shared group granting media services write access to the media tree.";
    };

    umask = lib.mkOption {
      type = lib.types.str;
      default = "0002";
      description = "UMask for services writing into the shared media tree (keeps files group-writable).";
    };

    musicDir = lib.mkOption {
      type = lib.types.str;
      default = "/tank/media/music";
      description = "Shared music library directory.";
    };

    collaborators = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["zekurio"];
      description = "Regular users that should be added to the shared media group.";
    };

    fixExistingTrees = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Normalize existing permissions/ACLs under mediaDirs at boot and daily (safety net for tools that create 755/644).";
    };

    downloadsRoot = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/downloads";
      description = "Root directory for the shared download and import tree used by the usenet and soulseek automation.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.groups.${shareGroup} = {
      gid = shareGid;
    };

    users.users = lib.mkMerge [
      {
        ${shareUser} = {
          isSystemUser = true;
          group = shareGroup;
          home = "/var/lib/share";
          createHome = true;
          description = "Shared service account for media automation";
          uid = shareUid;
          extraGroups = [
            "video"
            "render"
          ];
        };
      }
      (lib.genAttrs cfg.collaborators (_: {
        extraGroups = lib.mkAfter [shareGroup];
      }))
    ];

    systemd.tmpfiles.rules = directoryRules ++ aclRules;

    # Safety-net sweep for tools that create 755/644 files despite UMask/ACLs.
    # Every service writing here already sets UMask 0002 and inherits default
    # ACLs, so a daily idle-priority pass avoids churning ZFS ARC and HDDs.
    systemd.services.mediaShare-fixperms = lib.mkIf fixExisting {
      description = "Normalize media share permissions and ACLs";
      after = ["local-fs.target" "zfs-mount.service"];
      inherit (config.modules.notify) onFailure;
      unitConfig.RequiresMountsFor = walkRoots;
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe normalizeTreeScript;
        Nice = 19;
        CPUSchedulingPolicy = "idle";
        IOSchedulingClass = "idle";
      };
    };

    systemd.timers.mediaShare-fixperms = lib.mkIf fixExisting {
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = "daily";
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };
  };
}
