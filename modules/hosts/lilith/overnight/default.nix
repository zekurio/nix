{
  config,
  lib,
  pkgs,
  ...
}: let
  # OpenRGB does not support the EVO75. The keyboard stays lit in monitor
  # standby, since the monitor's USB hub keeps powering it.
  evo75Light = pkgs.writers.writeGuile "evo75-light" {} ''
    ${builtins.readFile ./evo75_light.scm}
    (main (command-line))
  '';
in {
  # Overnight mode is on while this unit runs. It darkens the RGB LEDs and
  # blocks sleep, because DMS suspends after its idle timeout even while
  # agents work. Stopping it, also by logging out, undoes both. The widget
  # turns the monitor off, since only DMS can wake it on input again.
  systemd.user.services.overnight = {
    description = "Overnight agent run";
    partOf = ["graphical-session.target"];
    after = ["graphical-session.target"];
    # A rebuild during the night should not end the run.
    restartIfChanged = false;
    serviceConfig = {
      # Black instead of the Off mode, which the motherboard does not have.
      # LEDs that fail to switch should not keep the run from starting.
      ExecStartPre = [
        "-${lib.getExe pkgs.openrgb} --mode Static --color 000000"
        "-${evo75Light} off %t/overnight/evo75"
      ];
      # Holds the keyboard's brightness until ExecStopPost has restored it.
      RuntimeDirectory = "overnight";
      ExecStart = lib.escapeShellArgs [
        "${config.systemd.package}/bin/systemd-inhibit"
        "--what=sleep"
        "--mode=block"
        "--who=Overnight mode"
        "--why=Agents are running overnight"
        "${pkgs.coreutils}/bin/sleep"
        "infinity"
      ];
      ExecStopPost = [
        "-${evo75Light} restore %t/overnight/evo75"
        "-${config.systemd.package}/bin/systemctl --user start openrgb-apply.service"
      ];
    };
  };

  # Like the HDR toggle, Dux loads it once it is turned on under Settings,
  # Plugins, and the pill and tile are added in the bar and control center
  # editors.
  programs.dux-shell.plugins.Overnight.src = ./_dux-plugin;
}
