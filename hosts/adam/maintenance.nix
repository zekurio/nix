{lib, ...}: {
  # The shared server schedules run overnight. Space the store walks and
  # the weekly switch apart so they don't compete for the build slice.
  system.autoUpgrade.dates = lib.mkForce "Sun *-*-* 11:00:00";
  nix.gc.dates = lib.mkForce "14:30";
  nix.optimise.dates = ["16:00"];
  services.fstrim.interval = "Mon *-*-* 10:00:00";
}
