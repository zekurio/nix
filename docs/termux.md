# Termux on the Pixel

Build the APK on x86_64 Linux:

```bash
nix run .#termux --accept-flake-config
```

Nix pins the [source, ARM64 bootstrap and Android toolchain](../packages/termux/default.nix).
The [builder](../packages/termux/build.sh) runs Gradle outside the sandbox
with network access and signs the APK locally. Builds can differ.

Look for `termux.apk` in `$XDG_DATA_HOME/pixel-termux`, normally
`~/.local/share/pixel-termux`. Back up `release.p12` and `password` together
in secure storage. Anyone with both can sign updates. Lose either and you'll
need to reinstall. Keep both out of Git and the Nix store.

## Updates

Use `adb install -r` only for an existing install signed with the same key.
Check that `adb devices` lists just the intended phone.

```bash
adb devices -l
adb install -r "${XDG_DATA_HOME:-$HOME/.local/share}/pixel-termux/termux.apk"
```

For a source bump, update the revision and hash, compare upstream's
`gradle.properties` and bootstrap checksums with the pinned versions,
and check that the [theme patch](../packages/termux/material-you.patch)
still applies. Rebuild and verify the terminal, extra keys and keyboard.

## Switch from another distribution

Play Store, F-Droid and this build use different signing keys for the same
package. **Uninstalling deletes private data.** Back up the entire Termux
home, any custom files in the package prefix and a package list before
switching. Verify the encrypted backup and SSH fingerprints first. Keep
the decryption key separately backed up. Never put private keys in shared
Android storage. If a plugin requires a matching signature, sign it with
the same key.

Restore the home directory inside a fresh Termux installation. Reinstall
packages from its own repository instead of copying the previous prefix.
Verify SSH fingerprints before retiring the backup.

## Nushell profile

On Linux, build a profile archive from the desktop Starship settings and
Television history channel.

```bash
profile=$(nix build .#termux-profile --no-link --print-out-paths)
tar -czf pixel-profile.tgz -C "$profile" .
```

Copy the archive to the Termux home directory. Run these commands in Bash
inside Termux. The installer backs up the files it changes, regenerates shell
integrations and sets Nushell as the default. Rerun it after updating the
tools. If the desktop settings change, rebuild and copy the archive first.

```bash
pkg upgrade
pkg install nushell starship eza bat zoxide carapace television git openssh
mkdir -p ~/.config/pixel-profile
tar -xzf ~/pixel-profile.tgz -C ~/.config/pixel-profile
bash ~/.config/pixel-profile/profile.sh
```

## Pi over SSH

The profile installs [`pi-ssh`](coding-tools.md#run-pi-on-adam-or-lilith).
The Pixel needs its own SSH key. Pi and its login stay on the remote host.
Connect [WireGuard](dns.md#connect-a-device) away from home.

The installer leaves an existing `~/.ssh/config` alone. Check `ssh adam hostname`
and `ssh lilith hostname`. If the names don't resolve, add these entries before
any wildcard defaults:

```sshconfig
Host adam
    HostName 10.0.30.2
    User zekurio
Host lilith
    HostName 10.0.0.3
    User zekurio
```

## Colors

On Android 12 and later, the terminal and extra keys read Android's dark
wallpaper palette when the activity is created. The toolbar is transparent
so the terminal background extends under the keys. Explicit entries in
`~/.termux/colors.properties` override terminal defaults. Remove static
background, foreground, cursor and accent entries to follow Android colors.
Run `termux-reload-settings` to refresh the terminal or reopen the activity
to refresh both terminal and keys.
