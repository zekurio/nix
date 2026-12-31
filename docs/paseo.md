# Connect Lilith to Paseo

Boot Lilith into NixOS and keep it awake. From Sachiel, check
`ssh lilith hostname` on the LAN or over [WireGuard](dns.md#connect-a-device).
If needed, [wake Lilith](dns.md#wake-lilith-from-home).

## Start the host

On Lilith as `zekurio`, put the updated flake in `~/Git/nix`. If you already
use Paseo there, [preserve the existing directory](nixos.md#root-impermanence-on-lilith)
before rebooting. The new mount for `~/.paseo` keeps the host identity,
pairings, sessions and managed worktrees across boots. Desktop keeps its
client settings and theme selection in `~/.config/Paseo`, which also persists.

```bash
cd ~/Git/nix
nh os boot
sudo reboot
```

After reboot, check the user service locally or over SSH.

```bash
systemctl --user is-active paseo.service
paseo daemon status
codex login status
```

Expect `active`, a listener on `127.0.0.1:6767` and a connected relay.
If needed, run `codex login` on Lilith or `codex login --device-auth` over SSH.
For Git after a cold boot, [unlock Lilith's key](ssh.md#unlock-lilith-after-a-cold-boot).

Launch [Paseo Desktop](../hosts/lilith/apps/paseo.nix) from Dux or run
`paseo-desktop`. The [user service](../modules/nixos/paseo.nix) starts
before graphical login. Desktop connects to that daemon automatically.
Quitting the app leaves remote sessions running while Lilith is awake.

If the local host is missing, check `journalctl --user -u paseo.service -b -n 50`
and start the service with `systemctl --user start paseo.service` before
reopening Desktop.

## Connect the apps

On Lilith run `paseo daemon pair`, or run `ssh -t lilith paseo daemon pair`
on Sachiel. In Paseo Desktop on Sachiel, add a host with the pairing link.
On the Pixel, scan the QR code in Paseo. Keep both private. Anyone with
the link can get access. If the host requires invites, create a separate
[single-use invite](https://paseo.sh/docs/server/access-and-permissions.md#pairing-invitations)
for each device.

The [relay](https://paseo.sh/docs/server/remote-access.md) works away
from home without forwarding ports. For SSH instead, use **Settings →
Add host → Remote SSH** on Sachiel and enter `ssh://zekurio@lilith`.

Select Lilith and open `/home/zekurio/Git/nix`. Run `hostname` in the
workspace terminal and check that it prints `lilith`.

## Let Sachiel's agents use Lilith

Paseo stores [daemon connections](https://paseo.sh/docs/server/connected-hosts.md)
separately from app profiles. In Nushell on Sachiel, check `paseo host ls`.
If Lilith is missing, register it once using the relay, as for Adam.
This reads the pairing URI over SSH without saving it in shell history.

```nu
paseo host add (ssh lilith 'paseo daemon pair --json' | from json | get connectionUri) --label lilith
paseo host ls
```

Look for `lilith` to come online alongside `adam`. If Lilith sleeps, the
connection retries when it wakes.

## Connect Lilith to Sachiel and Adam

On Lilith Desktop, use **Settings → Add host → Paste invite link** once
for each destination. Create a separate device invite on each host. An
invite for Lilith's Desktop cannot also sign in its daemon.

For agents, check `paseo host ls` on Lilith. Both `sachiel` and `adam`
should be online. These are direct connections. A connection to Sachiel
does not give Lilith access to Adam through Sachiel.

Sachiel requires a saved sign-in over the relay. The
[Lilith override](../hosts/lilith/apps/paseo.nix) gives host connections
Paseo's per-host device store under `~/.paseo/hosts-devices`. To renew
a sign-in, use a fresh device invite with the Paseo CLI on Lilith with
`PASEO_HOME` set to that directory for the sign-in command alone.
Register the ordinary relay URI with the default daemon, without the
invite token. Keep the device keys and relay URIs out of Git.

## Match the Dux wallpaper

Log into Hyprland on Lilith. Change the wallpaper or toggle light and dark
mode in Dux once to render the [Matugen template](../hosts/lilith/desktop/theme/paseo.nix).
In Paseo, select Lilith and open **Settings → Plugins**. Plugins run
unsandboxed. If you trust the local theme, enable plugins there and run
these commands on Lilith.

```bash
paseo plugin install /home/zekurio/.paseo/dux-theme
paseo plugin ls dux-theme
```

Once it shows `running`, choose **Dux** in **Settings → Appearance** on
Lilith Desktop only. Leave Sachiel and the Pixel on their own themes.
Toggle the Dux mode again to verify
the palette changes. Matugen reloads just the theme plugin. Before the
first graphical login there is no wallpaper palette, but remote access
already works.
