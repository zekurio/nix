{lib, ...}: {
  modules.hyprland.extraConfig = lib.mkMerge [
    # Hyprland applies window blur globally, which turns transparent CSD shadow
    # margins on floating GTK windows and XWayland popups into frosted halos.
    # Only kitty is translucent on this desktop (DMS bars and popups are layer
    # surfaces), so disable window blur everywhere else and strip compositor
    # decorations from XWayland menus that draw their own rounded shadows.
    ''
      hl.window_rule({ match = { class = ".*" }, no_blur = true })
      hl.window_rule({ match = { class = [[^kitty$]] }, no_blur = false })

      hl.window_rule({
        match = { xwayland = true, float = true, title = [[^$]] },
        no_blur = true,
        no_shadow = true,
        rounding = 0,
        border_size = 0,
      })
      hl.window_rule({
        match = {
          class = [[^steam$]],
          title = [[^(?:Account|Notifications) Menu$|(?: Supernav| Root Menu)$|^notificationtoasts]],
        },
        no_blur = true,
        no_shadow = true,
        rounding = 0,
        border_size = 0,
      })
    ''

    # Utility windows, pickers and dialogs that open floating instead of tiled.
    # Electron and Qt apps report their desktop file name as the class on Wayland
    # and their window class under Xwayland, so each match accepts both.
    # gaming/workspace.nix floats Steam and the other game launchers.
    #
    # DMS's stock hyprland.lua only matches `xdg-desktop-portal`, missing
    # `xdg-desktop-portal-gtk`, and Dux Files saves its last tiled geometry as
    # maximized in session.json. Suppress maximize on Dux Files and cap both the
    # file manager and filepickers to landscape proportions so they do not open
    # near full screen height.
    ''
      hl.window_rule({ match = { modal = true }, float = true, center = true })

      hl.window_rule({
        match = { class = [[(?i)^(dev\.duxlabs\.files|dfiles)$]] },
        float = true,
        center = true,
        suppress_event = "maximize",
        size = "(monitor_w*0.45) (monitor_h*0.50)",
      })
      hl.window_rule({
        match = { class = [[(?i)^(xdg-desktop-portal(-.*)?|org\.freedesktop\.impl\.portal\.desktop\..*)$]] },
        float = true,
        center = true,
        size = "(monitor_w*0.42) (monitor_h*0.48)",
      })
      hl.window_rule({
        match = {
          title = [[(?i)^(Open( Files?| Folder)?|Save( Files?| As)?|Select( a)? (Files?|Folder|Directory)|Choose( a)? (Files?|Folder)|Datei(en)? öffnen|Datei speichern|Speichern unter|Ordner (öffnen|auswählen))$]],
        },
        float = true,
        center = true,
        size = "(monitor_w*0.42) (monitor_h*0.48)",
      })

      hl.window_rule({ match = { class = [[(?i)^hyprland-share-picker$]] }, float = true, center = true })
      hl.window_rule({ match = { class = [[(?i)^(hyprpolkitagent|polkit-gnome-authentication-agent-1|org\.kde\.polkit-kde-authentication-agent-1)$]] }, float = true, center = true })
      hl.window_rule({ match = { class = [[(?i)^(1password|com\.onepassword\.onepassword)$]] }, float = true, center = true })
      hl.window_rule({ match = { class = [[(?i)^(org\.coolercontrol\.)?coolercontrol$]] }, float = true, center = true })
      hl.window_rule({ match = { class = [[(?i)^(org\.openrgb\.)?openrgb$]] }, float = true, center = true })
      hl.window_rule({ match = { class = [[(?i)^(io\.github\.ilya_zlobintsev\.)?lact$]] }, float = true, center = true })
      hl.window_rule({ match = { class = [[(?i)^mullvad[- ]vpn$]] }, float = true, center = true })
      hl.window_rule({ match = { class = [[(?i)^(protontricks|yad|zenity)$]] }, float = true, center = true })
      hl.window_rule({ match = { title = [[(?i)^(Picture[- ]in[- ]Picture|Bild[- ]im[- ]Bild)$]] }, float = true, pin = true })
    ''
  ];
}
