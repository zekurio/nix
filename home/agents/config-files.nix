# Pi writes model choices and MCP preferences back to these files.
# Merge the managed keys on activation so the files stay writable.
{
  config,
  lib,
  pkgs,
  ...
}: let
  mergeJson =
    pkgs.writers.writeGuileBin "merge-json" {
      libraries = [pkgs.guile-json];
    } ''
      ${builtins.readFile ./merge_json.scm}
      (main (command-line))
    '';

  # Resolve symlinks before merge-json replaces the file by atomic rename.
  merge = path: file: ''
    run ${lib.getExe mergeJson} \
      --file "$(${pkgs.coreutils}/bin/realpath -m "$HOME"/${lib.escapeShellArg path})" \
      --settings ${lib.escapeShellArg (builtins.toJSON file.settings)} ${
      lib.concatMapStringsSep " " (key: "--delete ${lib.escapeShellArg key}") file.remove
    }
  '';
in {
  options.agents.configFiles = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        settings = lib.mkOption {
          inherit (pkgs.formats.json {}) type;
          default = {};
          description = "Keys merged over the file's own.";
        };
        remove = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Dotted key paths removed before the merge, which never drops a key itself.";
        };
      };
    });
    default = {};
    description = "Mutable JSON files to merge settings into, by path relative to the home directory.";
  };

  config = lib.mkIf config.agents.enable {
    home.activation.agentConfigFiles =
      lib.hm.dag.entryAfter ["writeBoundary"]
      (lib.concatStrings (lib.mapAttrsToList merge config.agents.configFiles));
  };
}
