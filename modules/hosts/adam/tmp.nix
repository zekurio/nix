{
  # Keep /tmp on the NVMe root rather than tmpfs: on a 16 GiB server running
  # coding agents and builds, a RAM-backed /tmp fills with scratch trees and
  # pushes live services into swap. Wipe it on boot and age out stale scratch
  # files after three days instead of systemd's ten-day default.
  boot.tmp.cleanOnBoot = true;

  systemd.tmpfiles.settings."10-tmp-age" = {
    "/tmp".q = {
      mode = "1777";
      user = "root";
      group = "root";
      age = "3d";
    };
  };
}
