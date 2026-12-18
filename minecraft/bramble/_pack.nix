{
  lib,
  fetchurl,
  runCommand,
  side,
}: let
  index = builtins.fromJSON (builtins.readFile ./modrinth.index.json);
  files = builtins.filter (file: file.env.${side} == "required") index.files;
  install = file: let
    src = fetchurl {
      url = builtins.head file.downloads;
      name = "bramble-" + lib.strings.sanitizeDerivationName (baseNameOf file.path);
      hash = builtins.convertHash {
        hash = file.hashes.sha512;
        hashAlgo = "sha512";
        toHashFormat = "sri";
      };
    };
  in "install -Dm644 ${src} \"$out\"/${lib.escapeShellArg file.path}";
in
  runCommand "bramble-${side}-${index.versionId}" {
    passthru = {
      inherit (index) dependencies versionId;
      paths = map (file: file.path) files;
    };
  } ''
    ${lib.concatMapStringsSep "\n" install files}
  ''
