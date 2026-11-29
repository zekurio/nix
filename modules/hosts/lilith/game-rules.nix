{
  # Mark Steam and Gamescope windows as game content so monitors.nix's vrr = 3
  # turns VRR on only for fullscreen games, not the desktop. Also enable
  # render_unfocused so winewayland games keep getting frame callbacks on hidden
  # workspaces instead of blocking FIFO present and crashing or timing out.
  modules.hyprland.extraConfig = ''
    hl.window_rule({
      match = { class = [[^(steam_app_.*|gamescope)$]] },
      content = "game",
      render_unfocused = true,
    })
  '';
}
