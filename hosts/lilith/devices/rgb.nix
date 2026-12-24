{
  config,
  pkgs,
  ...
}: {
  environment.systemPackages = [pkgs.openrgb];
  services.udev.packages = [pkgs.openrgb];
  hardware.i2c.enable = true;
  boot = {
    kernelModules = ["i2c-piix4"];
    # i2c-piix4 autoloads the SPD EEPROM driver, whose page selects collide
    # with OpenRGB writing to the ENE DRAM controllers on the same SMBus.
    # Nothing here reads SPD data, so keep it out.
    blacklistedKernelModules = ["ee1004"];
  };

  # Hyprland starts graphical-session.target, not xdg-desktop-autostart.target.
  # Hardware Static mode keeps the color after OpenRGB exits.
  home-manager.users.zekurio.systemd.user.services.openrgb-apply = {
    Unit = {
      Description = "Apply OpenRGB static color";
      After = ["graphical-session.target"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.openrgb}/bin/openrgb --mode Static --color FF050A";
    };
    Install.WantedBy = ["graphical-session.target"];
  };

  # RGB controllers lose their static color across sleep.
  modules.resume.userUnits.openrgb = {
    description = "Re-apply OpenRGB static color after resume";
    systemctl = "start openrgb-apply.service";
  };
}
