# Connect T3 Code

[Rebuild adam](rebuild.md#adam) first, then the desktops. Run `t3 --version`
on each host. On sachiel, the [CLI](../home/agents/t3code.nix) uses the
server bundled with the Homebrew app so both use the same version.

[Sign in to Pi](coding-tools.md#sign-in-to-pi-with-chatgpt) on the host
that will run the agent. Choose Pi when starting a thread. Check the
permission mode first. Older profiles may still grant full access.

## Link adam through T3 Connect

On sachiel, open T3 Code, go to Settings > Sharing & access and sign in.
Then run this on the LAN or over [WireGuard](dns.md#connect-a-device):

```bash
ssh -t adam 't3 connect link --headless'
```

Open the printed URL and confirm the code with the same account. Keep the
code private. Wait for authorization, then restart adam's T3 Code service when it's safe to
interrupt sessions. [NixOS manages the server](../modules/homelab/t3code.nix),
so skip the T3 background service installer.

```bash
ssh adam 'sudo systemctl restart t3code && t3 connect status'
```

Sign in on the Pixel or at [app.t3.codes](https://app.t3.codes). Select adam
and run `hostname` in the workspace terminal. If a previously paired entry
still points to an old private URL, add adam through T3 Connect and verify
it before removing that route. Enable **Require approval for new devices**
under Sharing & access to review new clients.

[Connect](https://t3.codes/docs/remote-access) can route through Cloudflare
outside the VPN. The server on adam binds to loopback and uses an outbound tunnel.
If the tunnel stays offline, check `journalctl -u t3code -b` on adam and
outbound port 7844. To disable remote access, run `t3 connect unlink` on adam.

## Share a desktop

On lilith or sachiel, sign in and enable T3 Connect under Sharing & access.
Keep the desktop awake and T3 Code running. On lilith, closing the window
sends the app to the tray when available. Quitting stops the server.

The [persistence list](../hosts/lilith/system/persistence.nix) keeps
`~/.pi`, `~/.t3` and `~/.config/t3code-v2` across reboots on lilith.

## Match lilith's wallpaper

Toggle Dux's light or dark mode to render the
[theme](../hosts/lilith/desktop/theme/t3code.nix), then select Dux in
T3 Code's appearance settings.
