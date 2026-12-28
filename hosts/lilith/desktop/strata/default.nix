{pkgs, ...}: let
  strataCtl = pkgs.writers.writePython3Bin "strata-ctl" {
    flakeIgnore = ["E501"];
  } (builtins.readFile ./strata_ctl.py);
in {
  home-manager.users.zekurio.home.file.".pi/agent/extensions/strata".enable = true;

  environment.systemPackages = [strataCtl];

  # Runs the selected preset's launch profile in the foreground so the bar
  # popout and control center detail view can start, switch, and unload it.
  systemd.user.services.strata = {
    description = "Strata local inference server";
    partOf = ["graphical-session.target"];
    after = ["graphical-session.target"];
    # A rebuild should not unload a running model or interrupt an active chat.
    restartIfChanged = false;
    serviceConfig = {
      ExecStart = "/run/current-system/sw/bin/strata-ctl serve";
      # Matches strata serve's 30 s default drain timeout on SIGTERM.
      TimeoutStopSec = 35;
    };
  };

  # Like HDR and Overnight, Dux loads it once it is turned on under Settings,
  # Plugins, and the pill and tile are added in the bar and control center
  # editors.
  programs.dux-shell.plugins.Strata.src = ./dux-plugin;
}
