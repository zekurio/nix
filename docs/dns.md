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
[shamshel/wireguard.nix](../modules/hosts/shamshel/wireguard.nix) and
[adam/wireguard.nix](../modules/hosts/adam/wireguard.nix). `adam` dials out to
`shamshel` with `PersistentKeepalive = 25`, so home WAN IP changes never break
connectivity and no inbound ports need to stay open on Flint.

Import the generated `pixel.conf` (via QR code in the WireGuard app) and
`sachiel.conf` profiles (backed up in 1Password). Keep the profiles and keys
private.

The profiles route Flint DNS (`10.0.30.1`), Adam (`10.0.30.2`) and Lilith
(`10.0.0.3`) through `shamshel` → `adam` without masquerading, so Adam sees the
individual peers. Keep [Caddy's allowlist](../modules/homelab/services/caddy/default.nix)
and Flint's static route (`10.1.0.0/24 → 10.0.30.2`) in sync with these
assignments. Never add `shamshel` (`10.1.0.1`) to `privateRanges`: it only
proxies public sites (`auth`, `photos`, `media`, `clips`, `ori`, `yt`) to Adam.

| Device | Tunnel address |
| --- | --- |
| Shamshel (hub) | `10.1.0.1` |
| Pixel | `10.1.0.2` |
| Sachiel | `10.1.0.3` |
| Adam (home peer) | `10.1.0.4` |

With Wi-Fi off on the phone, activate WireGuard and check for a recent
handshake. Open `https://t3.zekurio.me`. From Sachiel on an external network
with WireGuard enabled, check DNS, HTTPS and SSH separately.

```bash
dig +short @10.0.30.1 t3.zekurio.me
curl --fail --head https://t3.zekurio.me
ssh adam
```

Expect `10.0.30.2` from DNS. At home, use `10.0.0.1` as the resolver.
SSH to Adam uses its address directly so it also works during a DNS outage.

## Wake Lilith from home

Open [LuCI Wake on LAN](https://10.0.0.1:8443/cgi-bin/luci/admin/services/wol)
on the LAN. Select `br-lan` and Lilith (`18:C0:4D:0C:2B:25`), enable
broadcast and click **Wake up host**. Waking from shutdown requires the
motherboard to keep the Ethernet controller powered. The T3 desktop
server becomes available after login and starting the app.

## Restore the desktop tunnel after reinstalling Lilith

Lilith's [system service](../modules/hosts/lilith/t3code-tunnel.nix)
loads a dedicated key outside the Nix store. On a fresh install, generate
the key once and copy only its public part into
[Adam's restricted account](../modules/hosts/adam/t3code-tunnel.nix).

```bash
sudo install -d -m 0700 /var/lib/t3code-tunnel
sudo ssh-keygen -t ed25519 -N '' -C lilith-t3 -f /var/lib/t3code-tunnel/id_ed25519
sudo cat /var/lib/t3code-tunnel/id_ed25519.pub
```

Keep the key restrictions intact. After deploying Adam's change, restart
`t3code-tunnel.service` on Lilith. If Adam is reinstalled, verify its new
Ed25519 host key at the console before updating Lilith's pinned key.
