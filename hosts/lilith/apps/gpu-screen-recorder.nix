{
  config,
  lib,
  ...
}: {
  programs.gpu-screen-recorder = {
    enable = true;
    ui.enable = true;
  };

  # Hyprland starts graphical-session.target, not xdg-desktop-autostart.target,
  # so gsr-ui's own autostart toggle never fires. Keep the unit name distinct
  # from gpu-screen-recorder-ui.service, which gsr-ui treats as a deprecated
  # upstream unit and tries to disable on launch. Ordering after dms.service
  # and pipewire-pulse.service ensures the tray host and audio devices are up,
  # and running as a Home Manager unit keeps the session PATH for xdg-open and
  # post-save commands.
  home-manager.users.zekurio.systemd.user.services.gsr-ui = {
    Unit = {
      Description = "GPU Screen Recorder UI";
      After = [
        "graphical-session.target"
        "dms.service"
        "pipewire-pulse.service"
      ];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      ExecStart = "${lib.getExe config.programs.gpu-screen-recorder.ui.package} launch-daemon";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = ["graphical-session.target"];
  };
}
