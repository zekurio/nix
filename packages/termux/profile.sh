# Run inside Termux from the unpacked profile directory.
set -euo pipefail
: "${PREFIX:?Run inside Termux}"
cd "$(dirname "$0")"
base=${XDG_CONFIG_HOME:-$HOME/.config}
nu="$base/nushell"
backup=$(mktemp -d "$HOME/pixel-nu-backup.XXXXXXXX")
echo "Backing up shell settings in $backup"
for path in nushell/config.nu nushell/pixel starship.toml television/cable/nu-history.toml; do
  if [[ -e "$base/$path" ]]; then
    mkdir -p "$backup/$(dirname "$path")"
    cp -R "$base/$path" "$backup/$path"
  fi
done
mkdir -p "$nu/pixel" "$base/television/cable"
install -m 600 pi-ssh.nu "$nu/pixel/pi-ssh.nu"
install -m 600 starship.toml "$base/starship.toml"
install -m 600 nu-history.toml "$base/television/cable/nu-history.toml"
zoxide init nushell --cmd cd > "$nu/pixel/zoxide.nu"
tv init nu > "$nu/pixel/television.nu"
carapace _carapace nushell > "$nu/pixel/carapace.nu"
starship init nu > "$nu/pixel/starship.nu"
cat > "$nu/pixel/init.nu" <<'NU'
$env.config.show_banner = false
source zoxide.nu
source television.nu
source carapace.nu
source starship.nu
source pi-ssh.nu
alias cat = bat
alias la = eza -la --icons=never
alias ll = eza -lah --icons=never
alias lt = eza --tree --icons=never
NU
touch "$nu/config.nu"
if ! grep -Fxq 'source pixel/init.nu' "$nu/config.nu"; then
  printf '\nsource pixel/init.nu\n' >> "$nu/config.nu"
fi
nu --config "$nu/config.nu" -c 'which ll la lt cd ls cat pi-ssh'
chsh -s nu

# Android's app username isn't a login on the NixOS hosts.
if [[ ! -e "$HOME/.ssh/config" && ! -L "$HOME/.ssh/config" ]]; then
  mkdir -p -m 700 "$HOME/.ssh"
  (umask 077; cat > "$HOME/.ssh/config") <<'SSH'
Host adam adam.zekurio.me
    HostName 10.0.30.2
Host lilith
    HostName 10.0.0.3
Host adam adam.zekurio.me 10.0.30.2 lilith 10.0.0.3
    User zekurio
SSH
fi
