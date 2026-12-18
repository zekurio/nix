# Provision shamshel and migrate Fluxer

`shamshel` is a Hetzner Cloud `x86_64-linux` VPS running NixOS for public
services, starting with Fluxer. Attachments live in Cloudflare R2 so the
server stays stateless for media and easy to resize or reinstall.

## 1. Create the Hetzner Cloud VPS and firewall

Create an `x86_64` server in Nuremberg (`nbg1`) or Falkenstein (`fsn1`) with
any default Linux image (Debian or Ubuntu) and your SSH key:

- **CX23** (2 vCPU, 4 GB RAM, 40 GB NVMe, €5.99/mo + €0.50/mo IPv4) is the
  cheapest starting point. With R2 offloading SeaweedFS and the 4 GiB swapfile
  in [zram.nix](../modules/hosts/shamshel/zram.nix), it runs Fluxer comfortably.
- **CX33** (4 vCPU, 8 GB RAM, 80 GB NVMe, €8.99/mo + €0.50/mo IPv4) gives
  headroom for additional services later. You can rescale from CX23 to CX33
  in Hetzner Cloud without reinstalling.

Attach a Hetzner Cloud Firewall allowing inbound:

| Protocol | Port | Purpose |
| --- | --- | --- |
| TCP | `22` | OpenSSH (key-only, PQ KEX) |
| TCP | `80`, `443` | Caddy HTTP/HTTPS |
| UDP | `443` | Caddy HTTP/3 |
| TCP | `7881` | LiveKit WebRTC media fallback |
| UDP | `7882` | LiveKit WebRTC media |

Create a DNS-only (grey cloud) `A` record for `shamshel.zekurio.me` pointing
at the server's IPv4 address, and add a Flint
[AdGuard exception](http://10.0.0.1:3000/#custom_rules) so LAN and WireGuard
hosts resolve it externally:

```text
@@||shamshel.zekurio.me^$dnsrewrite
```

## 2. Set up Cloudflare R2 for attachments

In Cloudflare R2 (the same account used by [the binary cache](cache.md)):

1. Create four private buckets:
   - `fluxer`
   - `fluxer-uploads`
   - `fluxer-reports`
   - `fluxer-harvests`
2. On `fluxer-uploads`, add a lifecycle rule to delete objects after **1 day**
   (replaces SeaweedFS's `uploadsTtl = "1d"`).
3. Create an R2 Account API token scoped to **Object Read & Write** on those
   four buckets only. Back up the credentials in 1Password.
4. Put the token's Access Key ID into
   [services.nix](../modules/hosts/shamshel/services.nix) under
   `services.fluxer.s3.accessKeyId`.

## 3. Create shamshel's age key and secrets file

Generate a dedicated PQ age key for `shamshel` so the public VPS cannot
decrypt `adam`'s secrets:

```bash
umask 077
keydir=$(mktemp -d)
age-keygen -pq -o "$keydir/shamshel.key"
```

1. Save `$keydir/shamshel.key` in 1Password.
2. Append it to your local `~/.config/sops/age/keys.txt`.
3. Add the printed `age1pq1...` recipient and a `secrets/shamshel\.yaml$`
   creation rule to [`.sops.yaml`](../.sops.yaml).
4. Create `secrets/shamshel.yaml` with `sops secrets/shamshel.yaml`:
   - `caddy_env`: `CLOUDFLARE_API_TOKEN=...` (same DNS-01 token scope as `adam`).
   - All 17 `fluxer_*` keys from [secrets.nix](../modules/homelab/services/fluxer/secrets.nix),
     copied verbatim from `adam` **except** `fluxer_s3_secret_access_key`,
     which gets the new R2 Secret Access Key.
5. Stage the new secrets file (`git add .sops.yaml secrets/shamshel.yaml`)
   and verify with `nix flake check --accept-flake-config --option abort-on-warn true`.

## 4. Install NixOS with `nixos-anywhere`

Keep the temporary key directory from step 3 ready so `nixos-anywhere` places
the age key before first boot:

```bash
extra=$(mktemp -d)
install -Dm600 "$keydir/shamshel.key" "$extra/var/lib/sops-nix/key.txt"

nix run github:nix-community/nixos-anywhere -- \
  --flake .#shamshel \
  --extra-files "$extra" \
  root@shamshel.zekurio.me

rm -rf "$extra" "$keydir"
```

Once `shamshel` reboots into NixOS, log in as `zekurio` and stop Fluxer until
the state migration completes:

```bash
ssh shamshel 'sudo systemctl stop fluxer.target'
```

To enable Hetzner's routed IPv6 `/64` later, add the assigned `<prefix>::1/64`
address and `Gateway = "fe80::1"` in
[networking.nix](../modules/hosts/shamshel/networking.nix) and add an `AAAA`
record in Cloudflare.

## 5. Migrate Fluxer state from adam

### Pre-sync attachments while adam stays online

On `adam`, sync SeaweedFS (`http://127.0.0.1:8333`) to the four R2 buckets
with `rclone` before taking downtime. Replace `<r2-access-key>`,
`<r2-secret-key>` and `<adam-seaweedfs-secret>` (from `sops` on your
workstation or `/run/secrets/fluxer_s3_secret_access_key` as root on `adam`):

```bash
ssh adam 'sudo bash -c '\''
  set -euo pipefail
  export RCLONE_CONFIG_SRC_TYPE=s3
  export RCLONE_CONFIG_SRC_PROVIDER=Other
  export RCLONE_CONFIG_SRC_ENDPOINT=http://127.0.0.1:8333
  export RCLONE_CONFIG_SRC_ACCESS_KEY_ID=fluxer
  export RCLONE_CONFIG_SRC_SECRET_ACCESS_KEY=$(cat /run/secrets/fluxer_s3_secret_access_key)
  export RCLONE_CONFIG_SRC_FORCE_PATH_STYLE=true

  export RCLONE_CONFIG_DST_TYPE=s3
  export RCLONE_CONFIG_DST_PROVIDER=Cloudflare
  export RCLONE_CONFIG_DST_ENDPOINT=https://04de66ad96a4d9db030547f44899566f.r2.cloudflarestorage.com
  export RCLONE_CONFIG_DST_REGION=auto
  export RCLONE_CONFIG_DST_ACCESS_KEY_ID="<r2-access-key>"
  export RCLONE_CONFIG_DST_SECRET_ACCESS_KEY="<r2-secret-key>"

  for b in fluxer fluxer-uploads fluxer-reports fluxer-harvests; do
    nix run nixpkgs#rclone -- sync "src:$b" "dst:$b" --fast-list --progress
  done
'\'''
```

### Cutover

1. **Freeze writers on `adam` and run a final attachment delta sync:**

   ```bash
   ssh adam 'sudo systemctl stop fluxer-api fluxer-worker fluxer-gateway fluxer-media-proxy fluxer-admin fluxer-app-proxy'
   # Re-run the rclone sync block above (only copies recent uploads).
   ssh adam 'sudo systemctl stop fluxer.target'
   ```

2. **Dump PostgreSQL and bundle Fluxer's host state on `adam`:**

   ```bash
   ssh adam 'sudo bash -c '\''
     set -euo pipefail
     umask 077
     mkdir -p /tmp/fluxer-migrate
     sudo -u postgres pg_dump -Fc fluxer > /tmp/fluxer-migrate/fluxer.dump
     tar -cpf /tmp/fluxer-migrate/state.tar -C / \
       var/lib/fluxer-secrets \
       var/lib/nats \
       var/lib/private/meilisearch
   '\'''
   ```

   (`meilisearch` uses `DynamicUser = true`, so its real state directory is
   `/var/lib/private/meilisearch` behind the `/var/lib/meilisearch` symlink.
   `/var/lib/redis-fluxer` is intentionally skipped: `adam` runs Redis 8 for
   Immich while `shamshel` runs Valkey, and KV data is ephemeral session/cache
   state.)

3. **Transfer and restore on `shamshel`:**

   ```bash
   ssh adam 'sudo cat /tmp/fluxer-migrate/fluxer.dump' \
     | ssh shamshel 'sudo tee /tmp/fluxer.dump >/dev/null'
   ssh adam 'sudo cat /tmp/fluxer-migrate/state.tar' \
     | ssh shamshel 'sudo tar -xpf - -C /'

   ssh shamshel 'sudo bash -c '\''
     set -euo pipefail
     sudo -u postgres psql -c "DROP DATABASE IF EXISTS fluxer;"
     sudo -u postgres psql -c "CREATE DATABASE fluxer OWNER fluxer;"
     sudo -u postgres pg_restore -d fluxer < /tmp/fluxer.dump
     rm -f /tmp/fluxer.dump
     systemctl start fluxer.target
   '\'''
   ```

4. **Switch DNS in both Cloudflare and Flint:**
   - Update Cloudflare `A` (and `AAAA` if configured) for `chat.zekurio.me` to
     `shamshel`'s IP, **DNS-only** (grey cloud — Caddy TLS and LiveKit media
     need direct reachability).
   - Add an AdGuard Home exception on Flint so LAN, WireGuard and `adam`
     (Blitzcrank and Orianna) resolve `chat.zekurio.me` to `shamshel`:

     ```text
     @@||chat.zekurio.me^$dnsrewrite
     ```

5. **Verify:**

   ```bash
   ssh shamshel 'systemctl status system-fluxer.slice && systemctl --failed'
   curl -fsS https://chat.zekurio.me/api/_health
   curl -fsS https://chat.zekurio.me/.well-known/fluxer | jq '{version, endpoints}'
   ```

   Test Pocket ID SSO sign-in, opening an old attachment, uploading a new one,
   joining a voice channel, Orianna (`ori.zekurio.me`) and Blitzcrank on `adam`.

6. **Clean up `adam` after a few days:**
   - Remove `/tmp/fluxer-migrate` on `adam`.
   - Set `services.homelab.fluxer.enable = false;` in
     [modules/hosts/adam/services.nix](../modules/hosts/adam/services.nix) and
     deploy `adam`.
   - Remove the `fluxer_*` keys from `secrets/adam.yaml`, drop the old `fluxer`
     PostgreSQL database on `adam`, and destroy `tank/fluxer` once satisfied.
