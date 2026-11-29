{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.notify;

  send = pkgs.writers.writeBabashkaBin "ntfy-send" {
    makeWrapperArgs = [
      "--set"
      "NTFY_URL_FILE"
      (toString cfg.urlFile)
    ];
  } (builtins.readFile ./ntfy_send.bb);

  # smartd pipes a mail with the full `smartctl -a` report, which overflows
  # ntfy's 4 KiB message limit. Drain it and send the summary smartd exports
  # in the environment instead.
  smartdMailer = pkgs.writeShellApplication {
    name = "smartd-ntfy";
    runtimeInputs = [pkgs.coreutils send];
    text = ''
      cat >/dev/null
      printf '%s\n' "$SMARTD_FULLMESSAGE" \
        | ntfy-send "$SMARTD_SUBJECT" urgent floppy_disk
    '';
  };

  # ZED passes the subject as the only argument and the event report on
  # stdin. A scrub or resilver that leaves the pool healthy is routine;
  # everything else is urgent.
  zedProgram = pkgs.writeShellApplication {
    name = "zed-ntfy";
    runtimeInputs = [
      config.boot.zfs.package
      pkgs.gnugrep
      send
    ];
    text = ''
      if zpool status -x ''${ZEVENT_POOL:+"$ZEVENT_POOL"} | grep -q healthy; then
        priority=default
        tags=floppy_disk
      else
        priority=urgent
        tags=rotating_light
      fi
      exec ntfy-send "$1" "$priority" "$tags"
    '';
  };

  notifyFailure = pkgs.writeShellApplication {
    name = "notify-failure";
    runtimeInputs = [
      config.systemd.package
      send
    ];
    text = ''
      unit=$1
      journalctl --unit "$unit" --lines 20 --output cat --no-pager \
        | ntfy-send "$unit failed on ${config.networking.hostName}" high warning
    '';
  };
in {
  options.modules.notify = {
    enable = lib.mkEnableOption "smartd, ZED and unit failure alerts pushed through ntfy";

    urlFile = lib.mkOption {
      type = lib.types.path;
      description = ''
        File holding the ntfy topic URL. Anyone who knows a topic on a
        public server can read and publish to it, so keep it secret.
      '';
    };

    onFailure = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = lib.optional cfg.enable "notify-failure@%n.service";
      readOnly = true;
      description = "Value for a unit's `onFailure` that reports its failure through ntfy; empty while notify is disabled.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = send;
      description = "`ntfy-send TITLE [PRIORITY] [TAGS] < MESSAGE`, for other modules' notifications.";
    };
  };

  config = lib.mkIf cfg.enable {
    # `sudo ntfy-send TITLE < message` tests the path by hand.
    environment.systemPackages = [send];

    systemd.services."notify-failure@" = {
      description = "Report the failure of %i through ntfy";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe notifyFailure} %i";
      };
    };

    services.smartd.notifications.mail = {
      enable = true;
      mailer = lib.getExe smartdMailer;
    };

    services.zfs.zed.settings = {
      # ZED only runs its mail notifier with an address set; zed-ntfy
      # ignores it.
      ZED_EMAIL_ADDR = "ntfy";
      ZED_EMAIL_PROG = lib.getExe zedProgram;
      ZED_EMAIL_OPTS = "'@SUBJECT@'";
      # Also report scrubs and resilvers that finish cleanly, so each
      # monthly scrub shows the alert path still works.
      ZED_NOTIFY_VERBOSE = true;
    };
  };
}
