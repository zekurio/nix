# Connect T3 Code

Before [rebuilding](rebuild.md), finish any running Paseo jobs and save work
from its managed worktrees. On Sachiel, Homebrew cleanup stops the daemon
and trashes `~/Library/Application Support/Paseo`. Back up that directory
and `~/.paseo` if you want to keep them. On Lilith the old persistent
directories stay on disk but are no longer mounted after reboot.
T3 Code uses its own sessions and credentials. Check the permission mode
on returning installations, since older profiles may still use Full access.

Rebuild Adam first, then the desktops. Run `t3 --version` on each machine.
[Sign in to Pi](coding-tools.md#use-a-chatgpt-subscription) on the machine
that will run the agent. Choose Pi when starting a new T3 Code thread.

## Link Adam through T3 Connect

On Sachiel, open T3 Code → Settings → Sharing & access and sign in.
To make Sachiel available from other devices, also enable T3 Connect there.
On the LAN or over [WireGuard](dns.md#connect-a-device), run the following command.

```bash
ssh -t adam 't3 connect link --headless'
```

Open the printed URL and confirm the code with the same account. Keep the
code private. Wait for authorization, then restart Adam when its sessions
can be interrupted. [NixOS manages the server](../modules/homelab/t3code.nix),
so skip the T3 background service installer.

```bash
ssh adam 'sudo systemctl restart t3code && t3 connect status'
```

Sign in on the Pixel or at [app.t3.codes](https://app.t3.codes). Select Adam
and run `hostname` in the workspace terminal. If a previously paired entry
still points to an old private URL, add Adam through T3 Connect and verify
it before removing that route. Enable **Require approval for new devices**
under Sharing & access to review new clients.

[Connect](https://t3.codes/docs/remote-access) can route through Cloudflare
outside the VPN. Adam binds to loopback and uses an outbound tunnel.
If the tunnel stays offline, check `journalctl -u t3code -b` on Adam and
outbound port 7844. To disable remote access, run `t3 connect unlink` on Adam.

On Lilith, sign in and enable T3 Connect under Sharing & access. Keep the
desktop hosts awake with T3 Code running. Lilith closes to the tray when
available. Quitting the app stops its server.

## Match Lilith's wallpaper

Toggle Dux's light or dark mode to render the
[theme](../hosts/lilith/desktop/theme/t3code.nix), then select Dux in
T3 Code's appearance settings.
