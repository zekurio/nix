{
  home-manager.users.zekurio = {
    config,
    lib,
    pkgs,
    ...
  }: let
    inherit (config.dux.colors) alpha cssVars variants;
    inherit (variants) dark light;

    adwaitaForSteam = pkgs.callPackage ../../../../packages/adwaita-for-steam.nix {};

    steamDir = "${config.xdg.dataHome}/Steam";
    steamIndex = "${steamDir}/steamui/index.html";
    cssTarget = "${steamDir}/adwaita-dux.css";

    ld = l: d: "light-dark(${l}, ${d})";

    vars = {
      # Steam runs under XWayland and does not reliably track the Wayland
      # portal colour scheme, so pin light/dark to Dux's active mode.
      adw-color-scheme = "<* if {{is_dark_mode}} *>dark<* else *>light<* endif *> !important";

      # Accent and semantic backgrounds stay plain colours because derived.css
      # feeds them into oklab(from ...), which rejects nested light-dark().
      adw-accent-bg-light = light.accent.hex;
      adw-accent-bg-dark = dark.accent.hex;
      adw-accent-fg = ld light.onAccent.hex dark.onAccent.hex;
      adw-accent = ld light.accent.hex dark.accent.hex;

      adw-destructive-bg-light = light.error.hex;
      adw-destructive-bg-dark = dark.error.hex;
      adw-destructive-fg = ld "{{colors.on_error.light.hex}}" "{{colors.on_error.dark.hex}}";

      adw-success-bg-light = light.ansi.green.hex;
      adw-success-bg-dark = dark.ansi.green.hex;
      adw-success-fg = ld light.onAccent.hex dark.onAccent.hex;

      adw-warning-bg-light = light.ansi.yellow.hex;
      adw-warning-bg-dark = dark.ansi.yellow.hex;

      adw-error-bg-light = light.error.hex;
      adw-error-bg-dark = dark.error.hex;
      adw-error-fg = ld "{{colors.on_error.light.hex}}" "{{colors.on_error.dark.hex}}";

      adw-window-bg = ld light.base.hex dark.base.hex;
      adw-window-fg = ld light.text.hex dark.text.hex;

      adw-view-bg = ld light.panel.hex dark.panel.hex;
      adw-view-fg = ld light.text.hex dark.text.hex;

      adw-headerbar-bg = ld light.sidebar.hex dark.sidebar.hex;
      adw-headerbar-fg = ld light.text.hex dark.text.hex;
      adw-headerbar-backdrop = ld light.base.hex dark.base.hex;
      adw-headerbar-shade = ld (alpha light.border 60) (alpha dark.border 70);

      adw-sidebar-bg = ld light.sidebar.hex dark.sidebar.hex;
      adw-sidebar-fg = ld light.text.hex dark.text.hex;
      adw-sidebar-backdrop = ld light.base.hex dark.base.hex;
      adw-sidebar-shade = ld (alpha light.border 50) (alpha dark.border 60);

      adw-secondary-sidebar-bg = ld light.raised.hex dark.raised.hex;
      adw-secondary-sidebar-fg = ld light.text.hex dark.text.hex;
      adw-secondary-sidebar-backdrop = ld light.base.hex dark.base.hex;
      adw-secondary-sidebar-shade = ld (alpha light.border 50) (alpha dark.border 60);

      adw-card-bg = ld light.raised.hex dark.raised.hex;
      adw-card-fg = ld light.text.hex dark.text.hex;
      adw-card-shade = ld (alpha light.border 50) (alpha dark.border 60);

      adw-dialog-bg = ld light.floating.hex dark.floating.hex;
      adw-dialog-fg = ld light.text.hex dark.text.hex;

      adw-popover-bg = ld light.floating.hex dark.floating.hex;
      adw-popover-fg = ld light.text.hex dark.text.hex;
      adw-popover-shade = ld (alpha light.border 60) (alpha dark.border 70);

      adw-thumbnail-bg = ld light.surface.hex dark.surface.hex;
      adw-thumbnail-fg = ld light.text.hex dark.text.hex;

      adw-shade = ld (alpha light.border 40) (alpha dark.border 50);
      adw-banner = ld light.surface.hex dark.surface.hex;

      adw-user-offline = ld light.faintText.hex dark.faintText.hex;
      adw-user-online = ld light.ansi.blue.hex dark.ansi.blue.hex;
      adw-user-ingame = ld light.ansi.green.hex dark.ansi.green.hex;
    };

    template = pkgs.writeText "steam-dux.css" ''
      :root {
      ${cssVars vars}}
    '';

    # Atomically swap custom.css when the current store build is already
    # installed so a running Steam client never hits a missing directory while
    # matugen updates the palette. Run the full installer on first install,
    # package updates, or after a Steam client update overwrites index.html.
    applyScript = pkgs.writeShellScript "adwaita-for-steam-apply" ''
      set -eu
      if [ ! -f "${steamIndex}" ] || [ ! -f "${cssTarget}" ]; then
        exit 0
      fi
      skinDir="${steamDir}/steamui/adwaita"
      stamp="$skinDir/.nix-drv"
      customCss="$skinDir/custom.css"
      if ${pkgs.gnugrep}/bin/grep -q '/adwaita/config.css' "${steamIndex}" \
        && [ -f "$stamp" ] && [ "$(${pkgs.coreutils}/bin/cat "$stamp")" = "${adwaitaForSteam}" ] \
        && [ -f "$customCss" ]; then
        tmp=$(${pkgs.coreutils}/bin/mktemp "$skinDir/.custom.css.XXXXXX")
        ${pkgs.coreutils}/bin/cp "${cssTarget}" "$tmp"
        ${pkgs.coreutils}/bin/chmod 644 "$tmp"
        ${pkgs.coreutils}/bin/mv -f "$tmp" "$customCss"
        exit 0
      fi
      ${adwaitaForSteam}/bin/adwaita-for-steam \
        --target "${steamDir}" \
        --color-scheme auto \
        --accent-color theme \
        --font system \
        --windowcontrols-theme adwaita \
        --windowcontrols-layout gnome \
        --custom-css "${cssTarget}"
      printf '%s\n' "${adwaitaForSteam}" > "$stamp"
    '';

    # Steam client updates replace steamui/index.html. Only re-run when the
    # patch tag is gone so patching index.html does not re-trigger itself.
    repatchScript = pkgs.writeShellScript "adwaita-for-steam-repatch" ''
      set -eu
      if [ ! -f "${steamIndex}" ] || [ ! -f "${cssTarget}" ]; then
        exit 0
      fi
      if ${pkgs.gnugrep}/bin/grep -q '/adwaita/config.css' "${steamIndex}"; then
        exit 0
      fi
      exec ${applyScript}
    '';
  in {
    # Adwaita-for-Steam patches static CSS into steamui without injecting code
    # into Steam's process. Placing the rendered CSS in Steam's persisted data
    # directory keeps it available across reboots if Steam updates before the
    # next Dux theme change.
    dux.templates.steam = {
      source = template;
      target = cssTarget;
      postHook = "${applyScript}";
    };

    home.activation.adwaitaForSteam = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run ${applyScript}
    '';

    systemd.user.services.adwaita-for-steam-repatch = {
      Unit.Description = "Reapply Adwaita-for-Steam after Steam client updates";
      Service = {
        Type = "oneshot";
        ExecStart = "${repatchScript}";
      };
    };

    systemd.user.paths.adwaita-for-steam-repatch = {
      Unit.Description = "Watch Steam UI index.html for client updates";
      Path.PathChanged = steamIndex;
      Install.WantedBy = ["graphical-session.target"];
    };
  };
}
