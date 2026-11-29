{pkgs, ...}: {
  modules.gaming.enable = true;

  # The Android emulator (enabled by default in home-manager) needs /dev/kvm,
  # which only exists with SVM enabled in firmware; README.md has the procedure.
  home-manager.users.zekurio.agents.desktop = true;

  environment = {
    sessionVariables = {
      NIXOS_OZONE_WL = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
    };
    systemPackages = with pkgs; [
      ddcutil
      libnotify
      mpv
      wl-clipboard
      zed-editor
    ];
  };
}
