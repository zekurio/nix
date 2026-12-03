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
  tailnetCidr = "100.64.0.0/10";
  smbTcpPorts = [
    139
    445
  ];
  smbUdpPorts = [
    137
    138
  ];
  mdnsUdpPort = 5353;
  nfsRootOptions = "ro,fsid=0,no_subtree_check";
  nfsShareOptions = "rw,sync,no_subtree_check,nohide,all_squash,anonuid=${toString shareUid},anongid=${toString shareGid},insecure";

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
  # POSIX ACLs make the group mode bits the mask, so the tmpfiles `d` chmod
  # to 0700 collapses the mask to --- and silently revokes the named ACLs on
  # these private roots. Re-open the mask in the rule right after each `d`;
  # systemd-tmpfiles applies rules in order.
  userShareDirectoryRules = lib.flatten (lib.mapAttrsToList (_: share: [
      "d ${builtins.toJSON share.path} 0700 ${share.owner} ${share.group} -"
      "a+ ${builtins.toJSON share.path} - - - - m::rwx"
    ])
    cfg.userShares);
  userLibraryDirectoryRules = lib.flatten (
    lib.mapAttrsToList (_: share: [
      "d ${builtins.toJSON share.libraryPath} 0700 ${share.owner} ${share.group} -"
      "a+ ${builtins.toJSON share.libraryPath} - - - - m::rwx"
    ])
    cfg.userShares
  );
  userShareOwners = lib.unique (map (share: share.owner) (lib.attrValues cfg.userShares));
  userSharePaths = lib.mapAttrsToList (_: share: share.path) cfg.userShares;
  immichLibraryPaths = lib.mapAttrsToList (_: share: share.libraryPath) cfg.userShares;

  userShareAclScript = pkgs.writeShellApplication {
    name = "media-share-user-library-acl";
    runtimeInputs = [
      pkgs.acl
      pkgs.findutils
    ];
    text = ''
      sharePaths=(${lib.concatStringsSep " " (map lib.escapeShellArg userSharePaths)})
      libraryPaths=(${lib.concatStringsSep " " (map lib.escapeShellArg immichLibraryPaths)})

      for share in "''${sharePaths[@]}"; do
        [ -d "$share" ] || continue
        # Each share is private to its owner over SMB; Immich may only traverse it.
        setfacl -m u:immich:--x,m::--x "$share"
      done

      for library in "''${libraryPaths[@]}"; do
        [ -d "$library" ] || continue

        # Keep each per-user share private while allowing Immich to read only the
        # explicitly named external-library subtree.
        find "$library" -type d -exec setfacl \
          -m u::rwx,g::---,o::---,m::r-x,u:immich:r-x \
          -m d:u::rwx,d:g::---,d:o::---,d:m::r-x,d:u:immich:r-x {} +
        find "$library" -type f -exec setfacl \
          -m u::rw-,g::---,o::---,m::r--,u:immich:r-- {} +
      done
    '';
  };

  userShareOptions = {name, ...}: {
    options = {
      owner = lib.mkOption {
        type = lib.types.str;
        default = name;
        description = "Unix user that owns and authenticates to this private share.";
      };

      group = lib.mkOption {
        type = lib.types.str;
        default = shareGroup;
        description = "Group assigned to the private share root.";
      };

      dataset = lib.mkOption {
        type = lib.types.str;
        default = "tank/shares/${name}";
        description = "ZFS dataset backing this user's private share.";
      };

      path = lib.mkOption {
        type = lib.types.str;
        default = "/tank/shares/${name}";
        description = "Filesystem path of this user's private share.";
      };

      quota = lib.mkOption {
        type = lib.types.str;
        default = "100G";
        description = "ZFS quota for this user's private share.";
      };

      libraryPath = lib.mkOption {
        type = lib.types.str;
        default = "/tank/shares/${name}/Fotos";
        description = "Immich external-library subtree inside this user's private share.";
      };
    };
  };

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

  sambaPasswdScript = pkgs.writeShellApplication {
    name = "media-share-samba-passwd";
    runtimeInputs = [
      config.services.samba.package
      pkgs.coreutils
    ];
    text = lib.concatStringsSep "\n" (
      lib.mapAttrsToList (user: file: ''
        pw=$(tr -d '\r\n' < ${lib.escapeShellArg file})
        if [ -z "$pw" ]; then
          echo "media-share-samba-passwd: empty password for ${user}" >&2
          exit 1
        fi
        if pdbedit --user=${lib.escapeShellArg user} >/dev/null 2>&1; then
          printf '%s\n%s\n' "$pw" "$pw" | smbpasswd -s ${lib.escapeShellArg user}
        else
          printf '%s\n%s\n' "$pw" "$pw" | smbpasswd -s -a ${lib.escapeShellArg user}
        fi
      '')
      cfg.samba.passwordFiles
    );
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

    samba.enable = lib.mkEnableOption "SMB shares for homelab files and media";

    samba.interfaces = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Network interfaces whose firewalls should allow SMB traffic.";
    };

    samba.discovery.enable = lib.mkEnableOption "Avahi/mDNS discovery for SMB shares";

    samba.discovery.interfaces = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Network interfaces Avahi should use for SMB service discovery. Empty means all eligible local interfaces.";
    };

    samba.passwordFiles = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      example = lib.literalExpression "{ zekurio = config.sops.secrets.smb_password_zekurio.path; }";
      description = ''
        Samba account passwords keyed by username. Each value is the path to a
        file containing the plaintext SMB password (typically a SOPS secret). A
        oneshot service creates or updates the matching tdbsam account before
        smbd starts; each referenced UNIX user must already exist.
      '';
    };

    nfs.enable = lib.mkEnableOption "NFSv4 exports for homelab files and media";

    userShares = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule userShareOptions);
      default = {};
      description = "Private per-user SMB shares and their Immich library subtrees.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions =
      (lib.mapAttrsToList (name: share: {
          assertion = lib.hasAttr share.owner config.users.users;
          message = "services.homelab.mediaShare.userShares.${name}.owner (${share.owner}) must be an existing NixOS user.";
        })
        cfg.userShares)
      ++ (lib.mapAttrsToList (name: share: {
          assertion = lib.hasAttr share.owner cfg.samba.passwordFiles;
          message = "services.homelab.mediaShare.userShares.${name} requires a Samba password file for ${share.owner}.";
        })
        cfg.userShares)
      ++ (lib.mapAttrsToList (name: share: {
          assertion = share.path == "/tank/shares/${share.owner}";
          message = "services.homelab.mediaShare.userShares.${name}.path must be /tank/shares/${share.owner} for the Meine Dateien SMB share.";
        })
        cfg.userShares)
      ++ map (name: {
        assertion = lib.hasAttr name config.users.users;
        message = "services.homelab.mediaShare.samba.passwordFiles.${name} requires a matching NixOS user.";
      })
      (lib.attrNames cfg.samba.passwordFiles);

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

    systemd.tmpfiles.rules = directoryRules ++ aclRules ++ userShareDirectoryRules ++ userLibraryDirectoryRules;

    systemd.services.mediaShare-user-library-acl = lib.mkIf (cfg.userShares != {} && config.services.homelab.immich.enable) {
      description = "Set service access to private shares and Immich libraries";
      wantedBy = ["multi-user.target"];
      before = ["immich-server.service"];
      after = [
        "local-fs.target"
        "systemd-tmpfiles-setup.service"
      ];
      inherit (config.modules.notify) onFailure;
      unitConfig.RequiresMountsFor = userSharePaths;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe userShareAclScript;
      };
    };

    networking.firewall.interfaces = lib.mkMerge [
      (lib.mkIf (cfg.samba.enable && cfg.samba.interfaces != []) (
        lib.genAttrs cfg.samba.interfaces (_: {
          allowedTCPPorts = smbTcpPorts;
          allowedUDPPorts = smbUdpPorts;
        })
      ))
      (lib.mkIf (cfg.samba.enable && cfg.samba.discovery.enable && cfg.samba.discovery.interfaces != []) (
        lib.genAttrs cfg.samba.discovery.interfaces (_: {
          allowedUDPPorts = [mdnsUdpPort];
        })
      ))
    ];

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

    services.samba = lib.mkIf cfg.samba.enable {
      enable = true;
      openFirewall = false;
      settings =
        {
          global = {
            "server string" = config.networking.hostName;
            "workgroup" = "WORKGROUP";
            "map to guest" = "Never";
            # Require SMB 3.1.1 with pre-auth integrity, signing, and
            # encryption, preferring AES-256-GCM over AES-128.
            "server min protocol" = "SMB3_11";
            "server signing" = "mandatory";
            "server smb encrypt" = "required";
            "server smb3 encryption algorithms" = "AES-256-GCM AES-256-CCM AES-128-GCM AES-128-CCM";
            "vfs objects" = "catia fruit streams_xattr";
            "fruit:metadata" = "stream";
            "fruit:model" = "MacSamba";
            "fruit:veto_appledouble" = "no";
            "fruit:wipe_intentionally_left_blank_rfork" = "yes";
            "fruit:delete_empty_adfiles" = "yes";
          };
        }
        // lib.optionalAttrs (cfg.userShares != {}) {
          "Meine Dateien" = {
            # Samba substitutes the authenticated Unix user here, keeping one
            # Finder volume name while each account reaches its own dataset.
            path = "/tank/shares/%u";
            "valid users" = lib.concatStringsSep " " userShareOwners;
            "create mask" = "0600";
            "directory mask" = "0700";
            "read only" = "no";
            "browseable" = "yes";
            "guest ok" = "no";
          };
        };
    };

    systemd.services.samba-passwd = lib.mkIf (cfg.samba.enable && cfg.samba.passwordFiles != {}) {
      description = "Provision Samba account passwords";
      before = ["samba-smbd.service"];
      requiredBy = ["samba-smbd.service"];
      after = ["systemd-tmpfiles-setup.service"];
      inherit (config.modules.notify) onFailure;
      unitConfig.RequiresMountsFor = "/var/lib/samba";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe sambaPasswdScript;
        NoNewPrivileges = true;
        PrivateTmp = true;
      };
    };

    services.avahi = lib.mkIf (cfg.samba.enable && cfg.samba.discovery.enable) {
      enable = true;
      nssmdns4 = true;
      openFirewall = cfg.samba.discovery.interfaces == [];
      settings = {
        server.allow-interfaces = lib.mkIf (cfg.samba.discovery.interfaces != []) cfg.samba.discovery.interfaces;
        publish = {
          disable-publishing = false;
          publish-addresses = true;
          publish-workstation = true;
        };
      };
      extraServiceFiles.smb = ''
        <?xml version="1.0" standalone='no'?><!--*-nxml-*-->
        <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
        <service-group>
          <name replace-wildcards="yes">%h</name>
          <service>
            <type>_smb._tcp</type>
            <port>445</port>
          </service>
        </service-group>
      '';
    };

    services.nfs.server = lib.mkIf cfg.nfs.enable {
      enable = true;
      # Explicit nohide on /tank/media avoids crossmnt exposing sibling
      # datasets (/tank/immich, /tank/fluxer, /tank/shares) over Tailscale.
      exports = ''
        /tank ${tailnetCidr}(${nfsRootOptions})
        /tank/media ${tailnetCidr}(${nfsShareOptions})
      '';
    };
  };
}
