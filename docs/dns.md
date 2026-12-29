# Private access through Flint

Flint's AdGuard Home wildcard (`||*.zekurio.me^$dnstype=A|AAAA|HTTPS,dnsrewrite=NOERROR;A;10.0.30.2`)
sends private `zekurio.me` hostnames to Adam at `10.0.30.2` while keeping
`AAAA`/`HTTPS` suppressed locally and letting `TXT`, `SOA` and other records
resolve upstream. Keep new Caddy virtual hosts private. Only add an
[AdGuard exception](http://10.0.0.1:3000/#custom_rules) for a name
that should resolve elsewhere.

Flint's `/etc/firewall.dns_order` exempts `10.0.30.2` from forced port-53
redirection so Caddy's `tls_resolvers` and authoritative DNS-01 checks reach
Cloudflare directly without hitting AdGuard's cache, while Adam's OS resolver
still points at `10.0.30.1`. Re-check that exemption after a Flint firmware
upgrade.

## Connect a device

`shamshel` acts as the WireGuard hub (`10.1.0.1/24`, UDP `51820`) configured in
[shamshel/wireguard.nix](../hosts/shamshel/wireguard.nix) and
[adam/wireguard.nix](../hosts/adam/wireguard.nix). `adam` dials out to
`shamshel` with `PersistentKeepalive = 25`, so home WAN IP changes never break
connectivity and no inbound ports need to stay open on Flint.

On Pixel, import `pixel.conf` via QR code in the WireGuard app. On Sachiel,
import `shamshel.conf` from `WireGuard - Shamshel (Sachiel)` in 1Password.
The Mac tunnel is named after its destination. Keep the profiles and keys private.

The profiles route Flint DNS (`10.0.30.1`), Adam (`10.0.30.2`) and Lilith
(`10.0.0.3`) through `shamshel` → `adam` without masquerading, so Adam sees the
individual peers. Keep [Caddy's allowlist](../modules/homelab/caddy.nix)
and Flint's static route (`10.1.0.0/24 → 10.0.30.2`) in sync with these
assignments. Never add `shamshel` (`10.1.0.1`) to `privateRanges`: it only
proxies public sites (`auth`, `photos`, `media`, `clips`, `ori`) to Adam.

| Device | Tunnel address |
| --- | --- |
| Shamshel (hub) | `10.1.0.1` |
| Pixel | `10.1.0.2` |
| Sachiel | `10.1.0.3` |
| Adam (home peer) | `10.1.0.4` |

With Wi-Fi off on the phone, activate WireGuard and check for a recent
handshake. Open `https://docs.zekurio.me`. From Sachiel on an external network
with WireGuard enabled, check DNS, HTTPS and SSH separately.

```bash
dig +short @10.0.30.1 docs.zekurio.me
curl --fail --head https://docs.zekurio.me
ssh adam
```

Expect `10.0.30.2` from DNS. At home, use `10.0.0.1` as the resolver.
SSH to Adam uses its address directly so it also works during a DNS outage.

## Roaming shells

Use `mosh adam` or `mosh lilith` on the LAN or through WireGuard. For Shamshel,
connect WireGuard and run `mosh shamshel-wg`. The alias uses Shamshel's tunnel
address and the same SSH host key as `ssh shamshel`. Only SSH is available
for shell access on its public address.

Mosh uses SSH to start a session, then UDP ports 60000–61000 for the terminal.
Leave the terminal open when switching networks or sleeping the Mac. Use
ordinary SSH for port forwarding, agent forwarding and non-interactive commands.

## Wake Lilith from home

Open [LuCI Wake on LAN](https://10.0.0.1:8443/cgi-bin/luci/admin/services/wol)
on the LAN. Select `br-lan` and Lilith (`18:C0:4D:0C:2B:25`), enable
broadcast and click **Wake up host**. Waking from shutdown requires the
motherboard to keep the Ethernet controller powered.
