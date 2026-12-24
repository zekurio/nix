{
  inputs,
  lib,
  pkgs,
  ...
}: let
  helium = inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default;
in {
  environment.systemPackages = [
    # The flake's wrapper misses two things nixpkgs' wrapGAppsHook would
    # add. Wrapping the finished package avoids re-running autoPatchelf over
    # the whole browser.
    (pkgs.symlinkJoin {
      inherit (helium) name meta;
      paths = [helium];
      nativeBuildInputs = [pkgs.makeWrapper];
      # While Hyprland is starting, DMS can inherit WAYLAND_DISPLAY before
      # XDG_SESSION_TYPE. Helium's auto mode then picks XWayland, where GTK
      # no longer reads DMS's theme. Select the Wayland backend explicitly.
      #
      # Chromium dlopens libgtk-3.so.0 for its GTK theme. autoPatchelfHook
      # keeps only DT_NEEDED libraries on the RUNPATH, so the flake's gtk3
      # never reaches the binary, and the GTK theme falls back to stock
      # colours without an error.
      #
      # GTK 3 outside Flatpak reads the theme name from GSettings, not the
      # settings portal. Without the schemas it cannot, and falls back to
      # settings.ini, which never changes while Helium runs. With them it
      # reads DMS's adw-gtk3 or adw-gtk3-dark from dconf and repaints when
      # DMS cycles the name after each theme change. The session's
      # GIO_EXTRA_MODULES already provides the dconf backend.
      postBuild = ''
        rm $out/bin/helium
        makeWrapper ${lib.getExe helium} $out/bin/helium \
          --add-flags --ozone-platform=wayland \
          --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [pkgs.gtk3]} \
          --prefix XDG_DATA_DIRS : ${lib.concatMapStringsSep ":" pkgs.glib.getSchemaDataDirPath [pkgs.gsettings-desktop-schemas pkgs.gtk3]}
      '';
    })
  ];

  # Hyprland's auto HDR offers a fullscreen window the HDR description it
  # would switch to, and switches once the window tags its surface PQ or
  # scRGB. Chromium renders into whatever the compositor prefers, so every
  # fullscreen page took the monitor to HDR, even without HDR content. HDR
  # video in Helium then needs the desktop toggle from hdr/default.nix.
  modules.hyprland.extraConfig = ''
    hl.window_rule({ match = { class = [[^helium$]] }, no_auto_hdr = true })
  '';

  # With an impermanent home, ~/.config/mimeapps.list starts empty on each
  # boot and xdg-open falls back to mimeinfo.cache, where dms-open.desktop
  # sorts ahead of helium.desktop. Pin the browser defaults in /etc/xdg so
  # DMS's browser picker stops taking over while ~/.config/mimeapps.list
  # stays writable for runtime URL handlers.
  xdg.mime.defaultApplications = {
    "text/html" = "helium.desktop";
    "application/xhtml+xml" = "helium.desktop";
    "x-scheme-handler/http" = "helium.desktop";
    "x-scheme-handler/https" = "helium.desktop";
  };
}
