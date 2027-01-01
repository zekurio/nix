{config, ...}: {
  networking.hostName = "lilith";
  nixpkgs.hostPlatform = "x86_64-linux";
  # DO NOT TOUCH THIS
  system.stateVersion = "26.05";

  # The Android emulator (enabled by default in home-manager) needs /dev/kvm,
  # which only exists with SVM enabled in firmware. See docs/coding-tools.md.
  home-manager.users.zekurio.agents = {
    desktopControl.enable = true;
    t3Desktop = true;
  };
  # The agents' desktop control types and clicks through ydotool.
  programs.ydotool.enable = true;
  users.users.zekurio.extraGroups = [config.programs.ydotool.group];
}
