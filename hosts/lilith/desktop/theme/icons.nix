{config, ...}: let
  dms = config.programs.dux-shell.package;
in {
  home-manager.users.zekurio = {
    config,
    lib,
    pkgs,
    ...
  }: let
    inherit (config.dux.colors.variants) dark light;

    duxIcons =
      lib.warnIf (pkgs ? dux-icons)
      "hosts/lilith/desktop/theme/icons.nix: pkgs.dux-icons is now in nixpkgs; drop packages/dux-icons.nix."
      (pkgs.callPackage ../../../../packages/dux-icons.nix {});

    paletteTarget = "${config.xdg.cacheHome}/dux-icons-palette.json";
    iconsRoot = "${config.xdg.dataHome}/icons";
    dmsSettings = "${config.xdg.configHome}/dms/settings.json";
    gtk3Settings = "${config.xdg.configHome}/gtk-3.0/settings.ini";
    gtk4Settings = "${config.xdg.configHome}/gtk-4.0/settings.ini";
    gsettingsSchemaDir = "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}";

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

    # DMS's IconImagePool caches rendered SVGs in memory keyed by file URL, so
    # overwriting ~/.local/share/icons/dux-icons in place leaves stale icons in
    # the launcher until DMS restarts. Publishing under a palette-keyed theme
    # name (dux-icons-<tile>-<glyph>) changes the URL on every colour change,
    # forces DMS, GTK and Qt to reload live, and still hits the cache cleanly
    # when returning to an earlier palette.
    applyScript = pkgs.writeShellScript "dux-icons-apply" ''
      set -eu
      if [ ! -f "${paletteTarget}" ]; then
        exit 0
      fi

      themeName=$(${pkgs.python3}/bin/python3 - "${paletteTarget}" <<'PY'
      import json, sys
      with open(sys.argv[1], "r", encoding="utf-8") as f:
          p = json.load(f)
      tile = p["tile"].lstrip("#").lower()
      glyph = p["glyph"].lstrip("#").lower()
      print(f"dux-icons-{tile}-{glyph}")
      PY
      )

      outDir="${iconsRoot}/$themeName"
      if [ ! -f "$outDir/.dux-icons-build" ]; then
        ${duxIcons}/bin/dux-icons \
          --out "$outDir" \
          --name "Dux Icons" \
          --palette "${paletteTarget}" \
          --inherits Adwaita,hicolor
      fi

      # Only switch active desktop icon settings if Dux Icons is currently
      # selected, so manually picking another icon theme in DMS is respected.
      if ${pkgs.python3}/bin/python3 - "${dmsSettings}" "$themeName" "${gtk3Settings}" "${gtk4Settings}" <<'PY'
      import json, os, pathlib, re, sys, tempfile

      settings_path = pathlib.Path(sys.argv[1])
      theme = sys.argv[2]
      gtk_paths = [pathlib.Path(p) for p in sys.argv[3:]]

      if not settings_path.is_file():
          sys.exit(1)

      data = json.loads(settings_path.read_text(encoding="utf-8"))
      keys = [k for k in ("iconThemeDark", "iconThemeLight") if str(data.get(k, "")).startswith("dux-icons")]
      if not keys:
          sys.exit(1)

      changed = False
      for k in keys:
          if data.get(k) != theme:
              data[k] = theme
              changed = True

      if changed:
          fd, tmp = tempfile.mkstemp(dir=settings_path.parent, prefix=".settings.", suffix=".json")
          with os.fdopen(fd, "w", encoding="utf-8") as f:
              json.dump(data, f, indent=2)
              f.write("\n")
          os.chmod(tmp, 0o644)
          os.replace(tmp, settings_path)

      for p in gtk_paths:
          if not p.is_file():
              continue
          text = p.read_text(encoding="utf-8")
          if re.search(r"^gtk-icon-theme-name\s*=", text, flags=re.M):
              new_text = re.sub(r"^gtk-icon-theme-name\s*=.*$", f"gtk-icon-theme-name={theme}", text, flags=re.M)
          else:
              new_text = text.rstrip("\n") + f"\ngtk-icon-theme-name={theme}\n"
          if new_text != text:
              fd, tmp = tempfile.mkstemp(dir=p.parent, prefix=".settings.", suffix=".ini")
              with os.fdopen(fd, "w", encoding="utf-8") as f:
                  f.write(new_text)
              os.chmod(tmp, 0o644)
              os.replace(tmp, p)
      PY
      then
        if [ -z "''${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "/run/user/$(${pkgs.coreutils}/bin/id -u)/bus" ]; then
          export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(${pkgs.coreutils}/bin/id -u)/bus"
        fi
        export XDG_DATA_DIRS="${gsettingsSchemaDir}:''${XDG_DATA_DIRS:-/run/current-system/sw/share}"
        ${pkgs.glib}/bin/gsettings set org.gnome.desktop.interface icon-theme "$themeName" 2>/dev/null || true
        ${dms}/bin/dms matugen qtengine --config-dir "${config.xdg.configHome}" --icon-theme "$themeName" 2>/dev/null || true
      fi

      for old in "${iconsRoot}/dux-icons" "${iconsRoot}"/dux-icons-*; do
        [ -d "$old" ] || continue
        [ "$old" = "$outDir" ] && continue
        ${pkgs.coreutils}/bin/rm -rf "$old"
      done
    '';
  in {
    home.packages = [duxIcons];

    dux.templates.dux-icons = {
      source = template;
      target = paletteTarget;
      postHook = "${applyScript}";
    };

    home.activation.duxIcons = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run ${applyScript}
    '';
  };
}
