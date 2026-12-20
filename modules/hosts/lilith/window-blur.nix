{
  # Hyprland applies window blur globally, which turns transparent CSD shadow
  # margins on floating GTK windows and XWayland popups into frosted halos.
  # Only kitty is translucent on this desktop (DMS bars and popups are layer
  # surfaces), so disable window blur everywhere else and strip compositor
  # decorations from XWayland menus that draw their own rounded shadows.
  modules.hyprland.extraConfig = ''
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
  '';
}
