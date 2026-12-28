{inputs, ...}: {
  home-manager.users.zekurio = {
    config,
    pkgs,
    ...
  }: {
    # Select Matugen once in Settings > Appearance. Lumen watches the file.
    dux.templates.lumen = {
      source = pkgs.writeText "lumen-matugen.toml" ''
        author = "zekurio"
        version = "1.0.0"
        description = "Light and dark colours from the current Dux wallpaper."

        ${builtins.readFile "${inputs.lumen}/assets/themes/matugen.toml"}
      '';
      target = "${config.xdg.configHome}/lumen/themes/matugen.toml";
    };
  };
}
