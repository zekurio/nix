{
  lib,
  pkgs,
  ...
}: let
  sans = "Fira Sans";
  mono = "FiraCode Nerd Font Mono";
  # Bibata's rounded, flat shapes are modelled on Material Design's cursors.
  cursor = "Bibata-Modern-Classic";
  cursorSize = 24;
in {
  environment = {
    systemPackages = with pkgs; [
      # DMS recolours its own copy of adw-gtk3 for GTK 3 apps.
      adw-gtk3
      # Fallback icon theme for dux-icons (toolbar, menu and symbolic icons).
      adwaita-icon-theme
      qtengine
      darkly
    ];
    # DMS rewrites qtengine's colour scheme and icon theme on every theme
    # change, and running Qt 6 apps repaint without a restart.
    sessionVariables.QT_QPA_PLATFORMTHEME = "qtengine";
    # Keep qtengine as the palette provider, but replace its Fusion widgets.
    sessionVariables.QT_STYLE_OVERRIDE = "Darkly";
  };
  # Puts the system profile's Qt plugins, qtengine among them, on
  # QT_PLUGIN_PATH.
  qt.enable = true;
  # Dux Icons and Adwaita are SVG. GTK apps that nixpkgs does not wrap find the
  # SVG loader only through the GDK_PIXBUF_MODULE_FILE this sets.
  programs.gdk-pixbuf.modulePackages = [pkgs.librsvg];

  fonts = {
    packages = with pkgs; [
      fira
      nerd-fonts.fira-code
      roboto-slab
    ];
    fontconfig.defaultFonts = {
      sansSerif = [sans];
      serif = ["Roboto Slab"];
      monospace = [mono];
    };
  };

  home-manager.users.zekurio = {
    # The shared profile disables user fontconfig on macOS and headless hosts;
    # Steam reads the user's fontconfig configuration on this desktop.
    fonts.fontconfig.enable = lib.mkForce true;

    # Sets XCURSOR_THEME and ~/.icons/default for apps that read neither
    # gsettings nor Hyprland. dux-shell.nix passes the name on to Hyprland.
    home.pointerCursor = {
      enable = true;
      package = pkgs.bibata-cursors;
      name = cursor;
      size = cursorSize;
    };
    # GTK apps and DMS's cursor settings read this key. pointerCursor.gtk
    # would set it too, but it turns on home-manager's GTK module, which
    # stops at the settings.ini files Plasma left behind.
    dconf.settings."org/gnome/desktop/interface" = {
      cursor-theme = cursor;
      cursor-size = cursorSize;
    };

    programs.zed-editor.userSettings = {
      # Zed bundles its own fonts and ignores fontconfig's defaults. Its
      # terminal follows the buffer font.
      ui_font_family = sans;
      buffer_font_family = mono;
      # Dux writes this family to ~/.config/zed/themes on every theme change.
      # Zed reloads it there and follows the appearance Dux sets for the
      # portal.
      theme = {
        mode = "system";
        light = "DankShell Light";
        dark = "DankShell Dark";
      };
    };
  };
}
