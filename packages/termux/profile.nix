{
  formats,
  runCommand,
}: let
  toml = (formats.toml {}).generate;
  cli = ../../modules/home/zekurio/cli;
  prompt = (import (cli + "/prompt.nix")).programs.starship.settings;
  history = (import (cli + "/television.nix")).programs.television.channels.nu-history;
in
  runCommand "pixel-termux-profile" {} ''
    mkdir -p "$out"
    cp ${toml "starship.toml" prompt} "$out/starship.toml"
    cp ${toml "nu-history.toml" history} "$out/nu-history.toml"
    cp ${./profile.sh} "$out/profile.sh"
  ''
