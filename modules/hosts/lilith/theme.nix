{pkgs, ...}: {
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
}
