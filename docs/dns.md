# Reach home services over WireGuard

[shamshel](../hosts/shamshel/wireguard.nix) listens on UDP 51820.
[adam](../hosts/adam/wireguard.nix) connects to it from home and sends a
keepalive every 25 seconds. Flint needs no inbound port forward.

## Connect a device

On the Pixel, scan the QR code for `pixel.conf` in the WireGuard app.
On sachiel, import `shamshel.conf` from the 1Password item
`WireGuard - Shamshel (Sachiel)`. Keep both profiles private.

| Device | Tunnel address |
| --- | --- |
| shamshel, hub | `10.1.0.1` |
| Pixel | `10.1.0.2` |
| sachiel | `10.1.0.3` |
| adam, home peer | `10.1.0.4` |

Both clients can reach adam, Flint DNS at `10.0.30.1` and SSH on lilith at
`10.0.0.3`. Only sachiel can also use Mosh on lilith through the tunnel.

Turn off Wi-Fi on the Pixel, enable WireGuard and check for a recent
handshake. Open `https://docs.zekurio.me`. On sachiel, connect from outside
the LAN and test each service separately.

```bash
dig +short @10.0.30.1 docs.zekurio.me
curl --fail --head https://docs.zekurio.me
ssh adam
```

Expect `10.0.30.2` from DNS. At home, use `10.0.0.1` as the resolver.
`ssh adam` uses the IP address directly, so it works even if DNS is down.

## Check DNS on Flint

Flint's [AdGuard Home rules](http://10.0.0.1:3000/#custom_rules) point
`*.zekurio.me` at adam on the LAN and over WireGuard:

```text
||*.zekurio.me^$dnstype=A|AAAA|HTTPS,dnsrewrite=NOERROR;A;10.0.30.2
```

This suppresses local `AAAA` and `HTTPS` answers. Other queries, including
`TXT` and `SOA`, go upstream. Add an exception only for names that should
resolve elsewhere, such as [the binary cache](cache.md).

After a Flint firmware upgrade, check that `/etc/firewall.dns_order` still
exempts `10.0.30.2` from port 53 redirection. Caddy needs to bypass AdGuard's
cache for DNS-01 checks. The system resolver on adam still uses `10.0.30.1`.

## Keep private sites private

The tunnel preserves client addresses. Flint needs a return route for
`10.1.0.0/24` via `10.0.30.2`. If peer addresses change, update the routes,
firewall rules and [Caddy allowlist](../modules/homelab/caddy.nix) together.

Leave new Caddy sites private. Never add shamshel's address, `10.1.0.1`, to
`privateRanges`. Its [public proxy](../hosts/shamshel/proxy.nix) forwards
only `auth`, `photos`, `media`, `clips` and `ori` to adam.

## Roaming shells

From sachiel, use `mosh adam` or `mosh lilith` on the LAN or over WireGuard.
For shamshel, connect WireGuard and run `mosh shamshel-wg`. The alias uses
the tunnel address and the same host key as `ssh shamshel`. The public
address accepts SSH but not Mosh.

Mosh uses SSH to start a session, then UDP ports 60000 through 61000 for the terminal.
Leave the terminal open when switching networks or sleeping the Mac. Use
ordinary SSH for port forwarding, agent forwarding and non-interactive commands.

## Wake lilith from home

Open [LuCI Wake on LAN](https://10.0.0.1:8443/cgi-bin/luci/admin/services/wol)
on the LAN. Select `br-lan` and lilith at `18:C0:4D:0C:2B:25`, enable
broadcast and click **Wake up host**. Waking from shutdown requires the
motherboard to keep the Ethernet controller powered.
