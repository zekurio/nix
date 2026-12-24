{
  home-manager.users.zekurio = {
    config,
    pkgs,
    ...
  }: {
    # Hyprland's screen-share picker uses Hyprtoolkit independently of Qt.
    dux.templates.hyprtoolkit = {
      source = pkgs.writeText "hyprtoolkit.conf" ''
        background = 0xff{{colors.surface.default.hex_stripped}}
        base = 0xff{{colors.surface_container.default.hex_stripped}}
        alternate_base = 0xff{{colors.surface_container_high.default.hex_stripped}}
        text = 0xff{{colors.on_surface.default.hex_stripped}}
        bright_text = 0xff{{colors.error.default.hex_stripped}}
        accent = 0xff{{colors.primary.default.hex_stripped}}
        accent_secondary = 0xff{{colors.tertiary.default.hex_stripped}}

        font_family = Fira Sans
        font_family_monospace = FiraCode Nerd Font Mono
        icon_theme = Papirus
        rounding_large = 16
        rounding_small = 8
      '';
      target = "${config.xdg.configHome}/hypr/hyprtoolkit.conf";
    };
  };
}
