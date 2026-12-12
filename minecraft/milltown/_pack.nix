{
  lib,
  fetchurl,
  runCommand,
  unzip,
  side,
}: let
  index = builtins.fromJSON (builtins.readFile ./modrinth.index.json);
  files = builtins.filter (file: file.env.${side} == "required") index.files;
  install = file: let
    src = fetchurl {
      url = builtins.head file.downloads;
      name = "milltown-" + lib.strings.sanitizeDerivationName (baseNameOf file.path);
      hash = builtins.convertHash {
        hash = file.hashes.sha512;
        hashAlgo = "sha512";
        toHashFormat = "sri";
      };
    };
  in "install -Dm644 ${src} \"$out\"/${lib.escapeShellArg file.path}";
in
  runCommand "milltown-${side}-${index.versionId}" {
    nativeBuildInputs = [unzip];
    passthru = {
      inherit (index) dependencies versionId;
    };
  } ''
    ${lib.concatMapStringsSep "\n" install files}
    unzip -q ${./Milltown.mrpack} 'overrides/mods/*.jar'
    cp overrides/mods/*.jar "$out/mods/"
  ''
