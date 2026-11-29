{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.notify;

  digest = pkgs.writers.writeBabashkaBin "disk-digest" {
    makeWrapperArgs = [
      "--prefix"
      "PATH"
      ":"
      (lib.makeBinPath (
        [pkgs.smartmontools]
        ++ lib.optional config.boot.zfs.enabled config.boot.zfs.package
      ))
      "--set"
      "DISK_DIGEST_HOST"
      config.networking.hostName
      "--set"
      "NTFY_SEND_BIN"
      (lib.getExe cfg.package)
    ];
  } (builtins.readFile ./disk_digest.bb);
in {
  options.modules.notify.diskDigest.enable = lib.mkEnableOption "a weekly ntfy report of SMART and pool state";

  config = lib.mkIf (cfg.enable && cfg.diskDigest.enable) {
    systemd.services.disk-digest = {
      description = "Weekly SMART and pool report through ntfy";
      # After both HDDs' weekend short self-tests, which the report lists.
      startAt = "Sun 10:00";
      inherit (cfg) onFailure;
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe digest;
        StateDirectory = "disk-digest";
      };
    };

    # Catch up on a report missed while the host was off.
    systemd.timers.disk-digest.timerConfig.Persistent = true;
  };
}
