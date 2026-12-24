{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.hdr;

  # HDR is on while this file exists. Outside the store, so the choice
  # survives rebuilds, and outside DMS's fragments, which it rewrites.
  stateFile = "${config.users.users.zekurio.home}/.local/state/hyprland/hdr";

  # Lua literals for the outputs' monitor fields. JSON strings and numbers
  # read the same in Lua.
  toLua = value:
    if lib.isAttrs value
    then "{ ${lib.concatMapStringsSep ", " (name: "[${builtins.toJSON name}] = ${toLua value.${name}}") (lib.attrNames value)} }"
    else builtins.toJSON value;

  # writeGuileBin replaces any makeWrapperArgs passed in its config attrset,
  # so append PATH and HDR_STATE_FILE on the resulting derivation.
  hdrMode =
    (pkgs.writers.writeGuileBin "hdr-mode" {} ''
      ${builtins.readFile ./hdr_mode.scm}
      (main (command-line))
    '').overrideAttrs (old: {
      makeWrapperArgs =
        old.makeWrapperArgs
        ++ [
          "--prefix"
          "PATH"
          ":"
          (lib.makeBinPath [config.programs.hyprland.package])
          "--set"
          "HDR_STATE_FILE"
          stateFile
        ];
    });

  # Named through the system profile: the shell reads Config.js once and
  # keeps this path until it restarts, so a switch replaces the target in
  # place.
  pluginConfig = pkgs.writeText "Config.js" ''
    .pragma library
    var config = ${builtins.toJSON {command = "/run/current-system/sw/bin/hdr-mode";}};
  '';
  duxPlugin = pkgs.runCommand "dux-hdr-toggle" {} ''
    cp -r ${./dux-plugin} $out
    chmod u+w $out
    cp ${pluginConfig} $out/Config.js
  '';
in {
  options.modules.hdr.outputs = lib.mkOption {
    type = with lib.types;
      attrsOf (submodule {
        options = {
          sdr = lib.mkOption {
            type = attrsOf (oneOf [str int float]);
            default = {};
            description = "hl.monitor fields for this output while HDR is off.";
          };
          hdr = lib.mkOption {
            type = attrsOf (oneOf [str int float]);
            description = "hl.monitor fields for this output while HDR is on.";
          };
        };
      });
    default = {};
    description = ''
      Monitor fields the HDR toggle merges into DMS's rules, keyed by the
      rule's output string.
    '';
  };

  config = {
    # DMS owns dms/outputs.lua and drops fields it has no setting for. Its
    # rules pass through this wrapper, which adds the fields for the current
    # mode, so DMS's display settings keep working in both. It has to be in
    # place before DMS's requires call hl.monitor.
    modules.hyprland.preConfig = ''
      do
        local outputs = ${toLua cfg.outputs}
        local state = io.open(${builtins.toJSON stateFile}, "r")
        local mode = state and "hdr" or "sdr"
        if state then state:close() end
        local monitor = hl.monitor
        hl.monitor = function(rule)
          local fields = outputs[rule.output]
          if fields then
            local merged = {}
            for key, value in pairs(rule) do merged[key] = value end
            for key, value in pairs(fields[mode]) do merged[key] = value end
            rule = merged
          end
          return monitor(rule)
        end
      end
    '';

    environment.systemPackages = [hdrMode];

    # A control center tile and bar pill that switch the desktop between SDR
    # and HDR. Dux loads it once it is turned on under Settings, Plugins;
    # the pill and tile still have to be added in the bar and control center
    # editors.
    programs.dux-shell.plugins.HdrToggle.src = duxPlugin;
  };
}
