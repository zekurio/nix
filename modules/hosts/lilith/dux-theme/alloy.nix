{
  home-manager.users.zekurio = {
    config,
    lib,
    pkgs,
    ...
  }: let
    inherit (config.dux.colors.variants) dark light;

    variant = v: surfaces: {
      appearance = v.mode;
      colors = lib.mapAttrs (_: color: color.hex) (
        surfaces
        // {
          inherit (v) text accent;
          textMuted = v.dimText;
          accentForeground = v.onAccent;
          success = v.ansi.green;
          warning = v.ansi.yellow;
          danger = v.error;
          info = v.ansi.blue;
          live = v.error;
        }
      );
    };
  in {
    # Alloy loads every .json file in its themes folder and watches it, so
    # changes from Dux apply live without a restart. Pick "Dux" once under
    # Settings > Appearance; with the system mode on, Alloy switches between
    # the light and dark variants with the portal appearance.
    #
    # Borders, dim and faint text, and the accent hover, active, and dim
    # steps are left out so Alloy derives them in OKLab from background,
    # text, and accent. Light surfaces step one notch gentler than dark so
    # Alloy's derived border stays darker than input.
    dux.templates.alloy = {
      source = (pkgs.formats.json {}).generate "alloy-dux.json" {
        version = 2;
        name = "Dux";
        variants = [
          (variant light {
            background = light.base;
            surface = light.sidebar;
            surfaceRaised = light.raised;
            surfaceSunken = light.raised;
            input = light.surface;
          })
          (variant dark {
            background = dark.base;
            surface = dark.raised;
            surfaceRaised = dark.surface;
            surfaceSunken = dark.frame;
            input = dark.strong;
          })
        ];
      };
      target = "${config.xdg.dataHome}/dev.zekurio.alloy/themes/dux.json";
    };
  };
}
