{
  home-manager.users.zekurio = {
    config,
    lib,
    pkgs,
    ...
  }: let
    inherit (config.dux.colors.variants) dark light;

    duxIcons =
      lib.warnIf (pkgs ? dux-icons)
      "modules/hosts/lilith/dux-theme/icons.nix: pkgs.dux-icons is now in nixpkgs; drop _dux-icons.nix."
      (pkgs.callPackage ./_dux-icons.nix {});

    paletteTarget = "${config.xdg.cacheHome}/dux-icons-palette.json";

    palette = variant: {
      tile = variant.accent.hex;
      glyph = variant.onAccent.hex;
    };

    template = pkgs.writeText "dux-icons-palette.json" ''
      <* if {{is_dark_mode}} *>
      ${builtins.toJSON (palette dark)}
      <* else *>
      ${builtins.toJSON (palette light)}
      <* endif *>
    '';

    applyScript = pkgs.writeShellScript "dux-icons-apply" ''
      set -eu
      if [ ! -f "${paletteTarget}" ]; then
        exit 0
      fi
      exec ${duxIcons}/bin/dux-icons \
        --palette "${paletteTarget}" \
        --inherits Adwaita,hicolor
    '';
  in {
    home.packages = [duxIcons];

    # dux-icons publishes ~/.local/share/icons/dux-icons atomically from Dux's
    # active primary and on_primary tokens on every wallpaper or theme change.
    dux.templates.dux-icons = {
      source = template;
      target = paletteTarget;
      postHook = "${applyScript}";
    };
  };
}
