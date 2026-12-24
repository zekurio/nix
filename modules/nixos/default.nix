{
  config,
  lib,
  ...
}: {
  i18n = {
    defaultLocale = "de_AT.UTF-8";
    supportedLocales = [
      "de_AT.UTF-8/UTF-8"
      "en_US.UTF-8/UTF-8"
    ];
    extraLocaleSettings.LC_TIME = "de_AT.UTF-8";
  };
  time.timeZone = "Europe/Vienna";

  hardware.enableRedistributableFirmware = lib.mkDefault true;
  programs.nix-ld.enable = true;

  # journald otherwise keeps up to 4 GiB, which is more history than anyone
  # reads back and makes journalctl searches slow.
  services.journald.settings.Journal.SystemMaxUse = "1G";

  # Each host sets its own schedule.
  system.autoUpgrade = {
    enable = true;
    flake = "github:zekurio/nix/main#${config.networking.hostName}";
    allowReboot = false;
  };

  # The rest of the Nix settings are shared with macOS in
  # modules/common/nix.nix. nix-darwin schedules garbage collection with
  # `interval` instead of `dates`.
  nix = {
    settings.trusted-users = [
      "root"
      "@wheel"
    ];
    gc.dates = lib.mkDefault "weekly";
  };
}
