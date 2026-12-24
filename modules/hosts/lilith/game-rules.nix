{
  # Mark Steam, Gamescope, UMU (Heroic/Faugus), PengVIn, Wine Wayland (*.exe)
  # and Minecraft windows as game content so monitors.nix's vrr = 3 applies
  # only to fullscreen games. Also keep render_unfocused on at 60 FPS so Wine
  # Wayland games do not stall or freeze on hidden workspaces. They open
  # floating on the workspace gaming-workspace.nix sets up.
  modules.hyprland.extraConfig = ''
    hl.config({ misc = { render_unfocused_fps = 60 } })
    hl.window_rule({
      match = { class = [[^(steam_app_.*|gamescope|umu-.*|pengvin-title|.*\.[eE][xX][eE]|com\.mojang\.minecraft|Minecraft(\*? .*)?)$]] },
      content = "game",
      render_unfocused = true,
      workspace = "name:gaming",
      float = true,
    })
  '';
}
