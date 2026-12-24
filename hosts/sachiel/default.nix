# MacBook Air (M5, 16 GB).
{lib, ...}: {
  nixpkgs.hostPlatform = "aarch64-darwin";
  system.stateVersion = 6;

  # nix-darwin's power.* options only wrap systemsetup, which cannot set
  # per-source pmset flags. Append after the power banner so Power Nap stays
  # off on battery while AC keeps the macOS default.
  system.activationScripts.power.text = lib.mkAfter ''
    /usr/bin/pmset -b powernap 0
  '';
}
