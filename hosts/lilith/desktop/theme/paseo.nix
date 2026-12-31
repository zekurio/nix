{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) paseo;
in {
  home-manager.users.zekurio = lib.mkIf config.modules.paseo.enable ({config, ...}: let
    inherit (config.dux.colors.variants) dark light;
    plugin = ".paseo/dux-theme";
    theme = c:
      builtins.toJSON {
        id = "dux";
        name = "Dux";
        appearance = c.mode;
        colors = {
          background = c.base.hex;
          foreground = c.text.hex;
          raised = c.raised.hex;
          control = c.surface.hex;
          border = c.border.hex;
          accent = c.accent.hex;
          mutedForeground = c.dimText.hex;
          ring = c.accent.hex;
          sidebar = c.sidebar.hex;
          sidebarHover = c.raised.hex;
          sidebarSelected = c.selection.hex;
          surface3 = c.surface.hex;
          surface4 = c.strong.hex;
          foregroundExtraMuted = c.faintText.hex;
        };
      };
  in {
    home.file."${plugin}/paseo-plugin.json".text = builtins.toJSON {
      id = "dux-theme";
      name = "Dux";
      requirements.paseo = ">=0.23.1";
    };

    # Paseo remembers one theme ID. Keep it across wallpaper and mode changes.
    dux.templates.paseo = {
      source = pkgs.writeText "paseo-dux.tsx" ''
        import type { PluginClientContext } from "@getpaseo/plugin/client";

        export default function contribute(client: PluginClientContext) {
          return client.addTheme(
            <* if {{is_dark_mode}} *>
              ${theme dark}
            <* else *>
              ${theme light}
            <* endif *>
          );
        }
      '';
      target = "${config.home.homeDirectory}/${plugin}/index.client.tsx";
      # Plugin installation and trust stay with the user.
      postHook = toString (pkgs.writeShellScript "reload-paseo-dux" ''
        file="$HOME/.paseo/config.json"
        if [ -f "$file" ] && ${lib.getExe pkgs.jq} -e '.pluginsEnabled and .plugins["dux-theme"].enabled' "$file" >/dev/null; then
          exec ${lib.getExe paseo} plugin reload dux-theme
        fi
      '');
    };
  });
}
