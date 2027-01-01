# Set up shamshel on Hetzner Cloud

shamshel runs Fluxer, connects [WireGuard peers](dns.md) and
[proxies public sites](../hosts/shamshel/proxy.nix) to adam. Fluxer stores
attachments in Cloudflare R2. Its database and generated keys live on the VPS.

**Before reinstalling**, copy the database backup and service state off the
VPS. [PostgreSQL backups](../hosts/shamshel/default.nix) run at 04:00 Vienna
time. They don't include `/var/lib/fluxer-secrets`, `/var/lib/nats` or
`/var/lib/private/meilisearch`. Save those directories separately.

The [original migration notes](https://github.com/zekurio/nix/blob/7afcfc04afe5e7316a1324a1428638a195d4d70a/docs/shamshel.md#5-migrate-fluxer-state-from-adam)
record the move from adam. Don't repeat the SeaweedFS sync on a reinstall.
It can delete objects from the live R2 buckets.

## Create the VPS

Choose an x86_64 server in Nuremberg, `nbg1`, with Debian or Ubuntu and your
SSH key. The [resource limits](../hosts/shamshel/limits.nix) assume 4 to 8 GiB
of RAM and a 40 to 80 GB disk. The [disk layout](../hosts/shamshel/disks.nix)
adds a 4 GiB swap file.

Allow these inbound ports in the Hetzner Cloud firewall:

| Protocol | Ports | Purpose |
| --- | --- | --- |
| TCP | `22` | SSH |
| TCP | `80`, `443` | HTTP and HTTPS |
| UDP | `443` | HTTP/3 |
| TCP | `7881` | LiveKit fallback |
| UDP | `7882` | LiveKit media |
| UDP | `51820` | WireGuard |

IPv4 uses DHCP. Check the assigned IPv6 prefix against
[network.nix](../hosts/shamshel/network.nix), which uses the first address
in the routed `/64` and gateway `fe80::1`. If the IPv4 address changes,
update the endpoint in [adam's WireGuard configuration](../hosts/adam/wireguard.nix)
and [rebuild adam](rebuild.md#adam).

## Check storage and secrets

Reuse the four private R2 buckets `fluxer`, `fluxer-uploads`, `fluxer-reports`
and `fluxer-harvests`. Only `fluxer-uploads` should expire objects after one
day. Leave `publicEndpoint` unset so browsers fetch attachments through
Fluxer's media proxy.

For a new R2 account API token, grant **Object Read & Write** on those four
buckets only. Save the credentials in 1Password. Set `services.fluxer.s3.accessKeyId`
in [fluxer.nix](../hosts/shamshel/fluxer.nix) and edit the secret with
`sops secrets/shamshel.yaml`.

Check the encrypted file against the modules:

- [Fluxer](../modules/homelab/fluxer/secrets.nix) uses the lowercase names
  of its environment variables, including `fluxer_s3_secret_access_key`.
- [Caddy](../modules/homelab/caddy.nix) reads `CLOUDFLARE_API_TOKEN` from
  `caddy_env` for DNS-01 challenges.
- [WireGuard](../modules/server/wireguard.nix) needs `wg_private_key` and a
  `wg_psk_<name>` for each [peer](../hosts/shamshel/wireguard.nix).

## Install NixOS

Restore shamshel's age key from 1Password. Check its recipient in
[.sops.yaml](../.sops.yaml). Never copy adam's private key to the VPS.

**The installer erases `/dev/sda`.** Verify the target IP, disk and backups
first. From the repository root, replace the example IP and key path, then
run these commands in Bash:

```bash
server=192.0.2.1
key=/path/to/shamshel.key
(
  set -eu
  extra=$(mktemp -d)
  trap 'rm -rf "$extra"' EXIT
  install -Dm600 "$key" "$extra/var/lib/sops-nix/key.txt"
  nix run github:nix-community/nixos-anywhere -- \
    --flake .#shamshel --extra-files "$extra" "root@$server"
)
```

After reboot, verify the new SSH host key through the Hetzner console.
Keep traffic off the replacement until you restore the data. Stop Fluxer
before restoring its database and state directories.

```bash
ssh "zekurio@$server" 'sudo systemctl stop fluxer.target'
```

## Switch traffic and test

After restoring the data, start `fluxer.target`. Point the Cloudflare `A`
and `AAAA` records for `shamshel.zekurio.me` and `chat.zekurio.me` at the
server. Use DNS only so clients can reach Caddy and LiveKit directly.
Check the [proxied sites](../hosts/shamshel/proxy.nix) if the IP changed.

Keep these [AdGuard exceptions](http://10.0.0.1:3000/#custom_rules) on Flint
so LAN and WireGuard clients also reach the VPS:

```text
@@||shamshel.zekurio.me^$dnsrewrite
@@||chat.zekurio.me^$dnsrewrite
```

```bash
ssh shamshel 'systemctl status system-fluxer.slice; systemctl --failed'
ssh shamshel 'sudo wg show wg0 latest-handshakes'
curl -fsS https://chat.zekurio.me/api/_health
curl -fsS https://chat.zekurio.me/.well-known/fluxer | jq '{version, endpoints}'
```

Sign in through Pocket ID, open an old attachment, upload a new one and join
a voice channel. Check Orianna and Blitzcrank on adam, then test
[private access](dns.md#connect-a-device) from outside the LAN.
