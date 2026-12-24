{
  home-manager.users.zekurio = {
    config,
    pkgs,
    ...
  }: let
    inherit (config.dux.colors.variants) dark light;
    palette = c: {
      background = c.base.hex;
      foreground = c.text.hex;
      border = c.border.hex;
      muted = c.surface.hex;
      muted_foreground = c.dimText.hex;
      overlay = "{{colors.scrim.${c.mode}.hex}}8c";
      overlay_foreground = dark.text.hex;
      secondary = c.raised.hex;
      secondary_hover = c.surface.hex;
      secondary_active = c.strong.hex;
      primary = c.accent.hex;
      primary_foreground = c.onAccent.hex;
      primary_hover = "${c.accent.hex}cc";
      danger = c.error.hex;
      danger_foreground = "{{colors.on_error.${c.mode}.hex}}";
      danger_hover = "${c.error.hex}cc";
      popover = c.floating.hex;
      popover_foreground = c.text.hex;
      progress_bar = c.accent.hex;
      selection = c.selection.hex;
      sidebar = c.sidebar.hex;
      sidebar_accent = c.surface.hex;
      sidebar_border = c.border.hex;
      title_bar_border = c.border.hex;
      table_head = "${c.base.hex}e6";
      table_head_foreground = c.dimText.hex;
      table_row_border = "${c.border.hex}80";
      table_hover = c.raised.hex;
      table_active = "${c.accent.hex}24";
      table_active_border = c.accent.hex;
      status_error = c.error.hex;
      status_success = c.ansi.green.hex;
      status_warning = c.ansi.yellow.hex;
      status_info = c.accent.hex;
    };
  in {
    # Sonora watches regular theme files and remembers one ID. Render the
    # active palette in place so switching modes keeps that selection.
    dux.templates.sonora = {
      source = pkgs.writeText "sonora-dux.json" ''
        {
          "name": "Dux",
          "author": "zekurio",
          "version": 1,
          "theme": <* if {{is_dark_mode}} *>
            ${builtins.toJSON (palette dark)}
          <* else *>
            ${builtins.toJSON (palette light)}
          <* endif *>
        }
      '';
      target = "${config.xdg.configHome}/sonora/themes/dux.json";
    };
  };
}
