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

## Add a private hostname on Adam

1. Keep the Caddy virtual host private. Flint's AdGuard Home wildcard
   already sends LAN clients to `10.0.30.2`.
2. In [AdGuard Home](http://10.0.0.1:3000/#custom_rules), copy the rule
   below and replace `t3` with the new name.

   ```text
   |t3.zekurio.me^$client=100.64.0.0/10,dnsrewrite=NOERROR;A;100.77.212.45
   ```

3. In [Tailscale DNS](https://login.tailscale.com/admin/dns), add Flint
   (`100.107.245.33`) as a custom nameserver restricted to the full hostname.
   Leave global DNS override off. Connected clients use the restricted
   resolver even at home.
4. From home, query both paths. Expect `10.0.30.2` first and
   `100.77.212.45` second.

   ```bash
   dig +short @10.0.0.1 t3.zekurio.me
   dig +short @100.107.245.33 t3.zekurio.me
   ```

If AdGuard logs the second query as `127.0.0.1`, check Flint's LuCI port
forward `Tailnet DNS to AdGuard`. Redirect TCP and UDP from zone
`tailscale0` addressed to `100.107.245.33:53` to local port `3053`.
Keep subnet route acceptance off on home clients to avoid routing
Adam's LAN address back through Flint's tunnel.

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

On the first switch from mutable Homebrew taps, the old checkout moves to
`/opt/homebrew/Library/Taps.before-nix`. To refresh the pinned definitions,
run `nix flake update homebrew-core homebrew-cask homebrew-tap` and switch.
Use `brew upgrade --cask <name>` to upgrade an installed app.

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

## Update coding agent versions

The daily `flake.lock` workflow refreshes `modules/home/zekurio/cli/agents/versions.json`
from upstream release manifests automatically. To pull a release as soon as it
ships without waiting for `llm-agents` or the daily run:

```bash
python3 modules/home/zekurio/cli/agents/update-versions.py
# Or pin a single agent or prerelease:
python3 modules/home/zekurio/cli/agents/update-versions.py codex=0.178.0-alpha.3
```

Then rebuild normally. Once `llm-agents` catches up to a version, Nix falls
back to its cached build automatically.

## Run Android emulators in T3 Code

`adam`, `lilith`, and `sachiel` carry an Android SDK (`~/Android/Sdk` on Linux,
`~/Library/Android/sdk` on macOS) and a `Pixel_9` virtual device for T3 Code's
Device panel. T3 Code looks for the SDK when its server starts. After the first
rebuild that adds it, reopen the desktop app on `lilith` or `sachiel`, and on
`adam` restart `t3code.service` once its sessions can end.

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

## Renew GitHub Actions cache tokens

Run annually from a machine with SSH access to Adam and GitHub secret access.
Each token can read and push to the shared cache. Keep it out of pull requests.

```bash
set -eo pipefail
for repo in silo-nix fluxer-nix alloy; do
  ssh -T adam "cd /tmp && sudo -n atticd-atticadm make-token --sub github-$repo --validity 1y --pull zekurio --push zekurio" |
    tr -d '\r\n' | gh secret set ATTIC_TOKEN --repo "zekurio/$repo"
done
```

## Edit secrets

Edit encrypted host secrets with sops, then rebuild the host:

```bash
sops secrets/adam.yaml
```

Keep plaintext out of `secrets/`. Age recipients live in `.sops.yaml`.

To rotate `adam`'s age key to a post-quantum hybrid key (`age1pq1...`,
ML-KEM-768 + X25519), back up the old key in 1Password first, then:

```bash
umask 077
age-keygen -pq -o /tmp/adam-pq.key
# Add the printed age1pq1... recipient to .sops.yaml alongside the old key,
# re-encrypt, and deploy the new key before dropping the old recipient:
sops updatekeys secrets/adam.yaml
ssh adam 'sudo install -Dm600 -o root -g root /dev/stdin /var/lib/sops-nix/key.txt' < /tmp/adam-pq.key
cat /tmp/adam-pq.key >> ~/.config/sops/age/keys.txt
rm -f /tmp/adam-pq.key
```

Once `adam` rebuilds and decrypts with the new key, remove the old `age1...`
recipient from `.sops.yaml` and run `sops updatekeys secrets/adam.yaml` again.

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
