{
  formats,
  runCommand,
}: let
  toml = (formats.toml {}).generate;
  prompt = (import ../../home/shell/prompt.nix).programs.starship.settings;
  history = (import ../../home/shell/television.nix).programs.television.channels.nu-history;
in
  runCommand "pixel-termux-profile" {} ''
    mkdir -p "$out"
    cp ${toml "starship.toml" prompt} "$out/starship.toml"
    cp ${toml "nu-history.toml" history} "$out/nu-history.toml"
    cp ${../../home/agents/pi-ssh.nu} "$out/pi-ssh.nu"
    cp ${./profile.sh} "$out/profile.sh"
  ''
