{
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
