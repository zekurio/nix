{
  # Mark Steam, Gamescope, UMU (Heroic/Faugus) and Wine Wayland (*.exe)
  # windows as game content so monitors.nix's vrr = 3 and direct_scanout = 2
  # apply only to fullscreen games. Also keep render_unfocused on at 60 FPS so
  # Wine Wayland games do not stall or freeze on hidden workspaces.
  modules.hyprland.extraConfig = ''
    hl.config({ misc = { render_unfocused_fps = 60 } })
    hl.window_rule({
      match = { class = [[^(steam_app_.*|gamescope|umu-.*|.*\.[eE][xX][eE])$]] },
      content = "game",
      render_unfocused = true,
    })
  '';
}
