{
  inputs,
  lib,
  pkgs,
  ...
}: let
  system = pkgs.stdenv.hostPlatform.system;
  upstream = inputs.pengvin.packages.${system}.pengvin;

  launcherDesktop = pkgs.makeDesktopItem {
    name = "pengvin";
    desktopName = "PengVIn Launcher";
    comment = "Set up and run the title";
    exec = "pengvin gui";
    icon = "pengvin";
    categories = ["Game"];
    startupWMClass = "pengvin";
  };

  titleDesktop = pkgs.makeDesktopItem {
    name = "pengvin-title";
    desktopName = "PengVIn Title";
    exec = "pengvin run";
    icon = "pengvin-title";
    noDisplay = true;
    startupWMClass = "pengvin-title";
  };

  # Upstream's flake only installs the wrapped binary; bundle its desktop
  # entries, icons and controller udev rules alongside it.
  pengvin = pkgs.symlinkJoin {
    name = "pengvin-${upstream.version}";
    paths = [
      # The nixpkgs Rust hook requires a system AWS-LC for aws-lc-sys.
      (lib.warnIf (upstream.version != "0.3.3")
        "hosts/lilith/gaming/pengvin.nix: review the AWS-LC override for PengVIn ${upstream.version}."
        (upstream.overrideAttrs (old: {
          buildInputs = old.buildInputs ++ [pkgs.aws-lc];
        })))
      launcherDesktop
      titleDesktop
    ];
    postBuild = ''
      for size in 256 512; do
        install -Dm644 "${inputs.pengvin}/crates/pengvin-gui/assets/icon-$size.png" \
          "$out/share/icons/hicolor/''${size}x''${size}/apps/pengvin.png"
        install -Dm644 "${inputs.pengvin}/crates/pengvin-gui/assets/title-$size.png" \
          "$out/share/icons/hicolor/''${size}x''${size}/apps/pengvin-title.png"
      done
      install -Dm644 -t "$out/lib/udev/rules.d" "${inputs.pengvin}"/udev/*.rules
    '';
  };
in {
  environment.systemPackages = [pengvin];
  # Ship 70-dualsense.rules and 70-8bitdo.rules before 73-seat-late.rules.
  services.udev.packages = [pengvin];
}
