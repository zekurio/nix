{lib, ...}: {
  modules.hyprland.extraConfig = lib.mkMerge [
    # Mark Steam, Gamescope, UMU (Heroic/Faugus), PengVIn, Wine Wayland (*.exe)
    # and Minecraft windows as game content so monitors.nix's vrr = 3 applies
    # only to fullscreen games. Also keep render_unfocused on at 60 FPS so Wine
    # Wayland games do not stall or freeze on hidden workspaces.
    ''
      hl.config({ misc = { render_unfocused_fps = 60 } })
      hl.window_rule({
        match = { class = [[^(steam_app_.*|gamescope|umu-.*|pengvin-title|.*\.[eE][xX][eE]|com\.mojang\.minecraft|Minecraft(\*? .*)?)$]] },
        content = "game",
        render_unfocused = true,
        workspace = "name:gaming",
        float = true,
      })
    ''

    # Games and their launchers share one named workspace where every window
    # floats. Launchers and the dialogs games open are laid out for a floating
    # desktop. A floating window also opens over a fullscreen game, where a
    # tiled one takes the game out of fullscreen, as
    # misc.on_focus_under_fullscreen does by default. The rule above
    # sends the games here.
    #
    # Static rules only see the title a window opens with, and the last match
    # wins, so Big Picture's own rule comes after the launchers'.
    #
    # Mod+G returns to the game from anywhere: the fullscreen game window if
    # there is one, else the game window focused last. Without a game it shows
    # the workspace and its launchers.
    ''
      hl.window_rule({ match = { workspace = "name:gaming" }, float = true })
      hl.window_rule({
        match = { class = [[(?i)^(steam|heroic|com\.heroicgameslauncher\.hgl|io\.github\.faugus\.faugus-launcher|pengvin|r2modman|(org\.prismlauncher\.)?prismlauncher)$]] },
        workspace = "name:gaming",
        float = true,
      })
      hl.window_rule({ match = { class = [[^steam$]], title = [[^Steam Big Picture Mode$]] }, tile = true })

      hl.bind("SUPER + G", function()
        local game
        for _, window in ipairs(hl.get_windows()) do
          if window.content_type == "game" then
            if window.fullscreen > 0 then
              game = window
              break
            end
            if not game or window.focus_history_id < game.focus_history_id then
              game = window
            end
          end
        end
        if game then
          hl.dispatch(hl.dsp.focus({ window = game }))
        else
          hl.dispatch(hl.dsp.focus({ workspace = "name:gaming" }))
        end
      end, { description = "Gaming: Focus Game" })
    ''
  ];
}
