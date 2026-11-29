# Deploying my systems

- `adam`: NixOS homelab server.
- `lilith`: NixOS desktop, dual-booting Windows.
- `sachiel`: MacBook Air with nix-darwin.

## Rebuild

For `adam`, push changes to `main`, then start the upgrade and follow its log:

```bash
ssh adam 'sudo systemctl start nixos-upgrade.service'
ssh adam 'journalctl -fu nixos-upgrade.service'
```

The automatic upgrade runs Sundays at 03:00. Reboot by hand for a new
kernel. If a build hits the unit's resource limits, build elsewhere and push
it to the cache.

For emergencies, run a direct rebuild. This bypasses the upgrade unit's limits:

```bash
ssh adam 'nixos-rebuild switch --flake github:zekurio/nix/main#adam --sudo'
```

On `lilith` or `sachiel`, rebuild from the local checkout with `nh`, which
finds `~/Git/nix` on its own and prints a package diff before activating:

```bash
nh os switch      # lilith
nh darwin switch  # sachiel
```

`nh os boot` activates on the next reboot instead. Stage new files first, as
with any git flake.

`lilith` also builds `main` every day and sets it as the boot default without
switching, so the daily `flake.lock` update CI pushes to `main` reaches it on the
next reboot. A reboot also drops any generation switched to from unpushed
local changes. `sachiel` needs `git pull` and `nh darwin switch`.

If `nh` is unavailable, rebuild directly. Keep `path:` so root can read the
user-owned checkout:

```bash
sudo nixos-rebuild switch --flake path:/home/zekurio/Git/nix#lilith
sudo darwin-rebuild switch --flake path:/Users/zekurio/Git/nix#sachiel
```

## Install NixOS

Boot the NixOS installer in UEFI mode and open a root shell:

```bash
sudo -i
export NIX_CONFIG='experimental-features = nix-command flakes'
nix-shell -p git --run 'git clone https://github.com/zekurio/nix.git /tmp/nix'
cd /tmp/nix
INSTALL_HOST=adam  # or lilith
lsblk -o NAME,SIZE,MODEL,MOUNTPOINTS
ls -l /dev/disk/by-id/
```

Edit `modules/hosts/$INSTALL_HOST/disko.nix`. Set `device` to the full
`/dev/disk/by-id/...` path for the system disk. On `lilith`, use the Samsung
NVMe. Leave the Intenso Windows drive alone.

The next command wipes the configured system disk and mounts it at `/mnt`:

```bash
nix run github:nix-community/disko -- \
    --mode destroy,format,mount --flake ".#${INSTALL_HOST}"
```

For `adam`, restore the saved age key before installing. Use the key matching
the recipient in `.sops.yaml`; the host does not generate one:

```bash
install -Dm600 -o root -g root /path/to/key.txt /mnt/var/lib/sops-nix/key.txt
```

Install from the same checkout so it uses the disk path you just set:

```bash
nixos-install --root /mnt --no-root-passwd --flake ".#${INSTALL_HOST}"
umount -Rl /mnt
reboot
```

Keep Secure Boot disabled on `lilith` until you enroll its keys below.

## Install macOS

Install upstream multi-user Nix, then open a new shell:

```bash
sh <(curl -L https://nixos.org/nix/install)
```

Use the upstream installer rather than Determinate so nix-darwin can manage Nix.
Clone the repository and build the first generation:

```bash
git clone git@github.com:zekurio/nix.git ~/Git/nix
sudo nix --extra-experimental-features 'nix-command flakes' \
    run nix-darwin/master#darwin-rebuild -- switch \
    --flake path:/Users/zekurio/Git/nix#sachiel
```

## Enroll Lilith's Secure Boot keys

Test NixOS and Windows with Secure Boot disabled, then put the firmware in
Setup/Custom Mode.

```bash
sudo sbctl status
sudo sbctl create-keys
sudo sbctl verify
sudo sbctl enroll-keys --microsoft --firmware-builtin
sudo sbctl list-enrolled-keys
sudo sbctl status
```

`create-keys` keeps existing keys. `verify` should show the Limine EFI executable
as signed; unsigned kernels are expected. Keep the Microsoft and firmware keys
when enrolling so Windows and the board's firmware components still boot.

Enable Secure Boot and reboot. `sudo sbctl status` should report Secure Boot
enabled and Setup Mode disabled. Test both systems again. Back up `/var/lib/sbctl`
securely; it contains private signing keys. Never commit it.

## Log in to the agents

Claude Code, Codex and opencode use their own logins. Run `claude` and
`/login`, `codex login`, and `opencode auth login` once per machine; on `adam`,
as zekurio, then restart `t3code.service` once its sessions can end.

## Run Android emulators in T3 Code

`adam` and `lilith` carry an Android SDK at `~/Android/Sdk` and a `Pixel_9`
virtual device for T3 Code's Device panel. T3 Code looks for the SDK when its
server starts. After the first rebuild that adds it, reopen the desktop app
on `lilith`, and on `adam` restart `t3code.service` once its sessions can end.

The emulator needs `/dev/kvm`. `lilith`'s firmware has virtualization off,
and the kernel logs `SVM disabled (by BIOS)`. Enable **SVM Mode** in the UEFI
setup, which Gigabyte lists under Tweaker, Advanced CPU Settings. Then check:

```bash
ls -l /dev/kvm
```

The virtual device is only created while it is missing. To start over with a
clean one, delete it and run Home Manager's activation again:

```bash
rm -r ~/.android/avd/Pixel_9.avd ~/.android/avd/Pixel_9.ini
sudo systemctl restart home-manager-zekurio.service
```

## Give Blitzcrank a Firecrawl key

Blitzcrank's web tools call Firecrawl. Create a key at `https://firecrawl.dev`,
put it under `firecrawl_api_key` with `sops secrets/adam.yaml`, keep
`FIRECRAWL_API_KEY` out of `blitzcrank_env`, and deploy. Blitzcrank restarts
with the new key.

## Set up the Tangled knot

The knot serves `knot.zekurio.me` and owns port 22, because the clone URLs
tangled.org shows carry no port. adam's sshd listens on 2200, which the
`adam` SSH alias sets; any other client needs `-p 2200`. On Flint, forward
WAN TCP 22 to `10.0.0.2:22`, and forward nothing to 2200.

After the first deploy, check that the knot answers:

```bash
curl https://knot.zekurio.me/xrpc/_health
```

Add the SSH public keys of every machine you push from to your tangled.org
account. The knot reads them from your PDS and caches them for up to an hour.
Register `knot.zekurio.me` at `https://tangled.org/settings/knots`. It turns
verified once tangled.org sees your DID as the knot's admin. Then ask the
indexer to crawl it:

```bash
curl -X POST https://index.tangled.network/xrpc/com.atproto.sync.requestCrawl \
    -H 'Content-Type: application/json' -d '{"hostname":"knot.zekurio.me"}'
```

To upgrade, read the release's section in
[Upgrading knots and spindles](https://tangled.org/docs/upgrading/knots-and-spindles/),
then move the `tangled` tag in `flake.nix`.

Keep `/var/lib/knot` when reinstalling adam; nothing else holds a copy. The
`knot_env` in sops alone is not enough: a new master key can't open the old
`sealed-keys`, and a knot started on an empty directory creates fresh keys.

## Edit secrets

Edit encrypted host secrets with sops, then rebuild the host:

```bash
sops secrets/adam.yaml
```

Keep plaintext out of `secrets/`. Age recipients live in `.sops.yaml`.

## Upgrade adam's PostgreSQL

`modules/hosts/adam/postgresql.nix` pins the major version. A bump moves the
cluster to `/var/lib/postgresql/<major>`, and switching without migrating
starts Immich, Fluxer and Alloy on an empty one. On `adam`, from the
checkout with the bump, before switching:

```bash
OLD=$(systemctl cat postgresql | grep -om1 '/nix/store/[^/ ]*-postgresql-and-plugins-[0-9.]*')
NEW=$(nix build --no-link --print-out-paths .#nixosConfigurations.adam.config.services.postgresql.finalPackage)
OLDDATA=/var/lib/postgresql/16 NEWDATA=/var/lib/postgresql/18

sudo systemctl stop immich-server immich-machine-learning alloy-server fluxer.target postgresql
sudo install -d -m 0700 -o postgres -g postgres "$NEWDATA"
# The old cluster has no data checksums; pg_upgrade needs both to match.
sudo -u postgres "$NEW/bin/initdb" -U postgres --no-data-checksums -D "$NEWDATA"
sudo -u postgres env -C "$NEWDATA" "$NEW/bin/pg_upgrade" -U postgres \
  --old-datadir "$OLDDATA" --new-datadir "$NEWDATA" \
  --old-bindir "$OLD/bin" --new-bindir "$NEW/bin" \
  --old-options "-c config_file=$OLDDATA/postgresql.conf" \
  --new-options "-c shared_preload_libraries=vchord"
```

Then switch to the new configuration, run
`sudo -u postgres vacuumdb --all --analyze-in-stages`, and delete `$OLDDATA`
once the services work.

## Set up adam's uptime checks

healthchecks.io alerts when adam stops pinging it, which covers adam being
down or offline. In a healthchecks.io project, create a ping key under
Settings and add an ntfy integration for the topic in `ntfy_url`, with "down"
at urgent priority. Add the key as `healthchecks_ping_key` with
`sops secrets/adam.yaml` and deploy. The first pings create the checks; then
set their schedules:

- `adam-heartbeat`: period 5 minutes, grace 10 minutes.
- `adam-upgrade`: Sunday 03:00, grace 3 hours.

`ssh adam 'sudo systemctl start healthchecks-heartbeat.service'` pings the
heartbeat by hand.
