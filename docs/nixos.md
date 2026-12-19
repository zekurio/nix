# Install NixOS on adam or lilith

## Choose the system disk

For `adam`, have the saved age key ready. For `lilith`, disable Secure Boot
before starting. Boot the NixOS installer in UEFI mode and open a root shell.

```bash
sudo -i
```

In the root shell, set `INSTALL_HOST` to the machine you are installing.

```bash
export NIX_CONFIG='experimental-features = nix-command flakes'
nix-shell -p git --run 'git clone https://github.com/zekurio/nix.git /tmp/nix'
cd /tmp/nix
INSTALL_HOST=adam  # or lilith
lsblk -o NAME,SIZE,MODEL,SERIAL,MOUNTPOINTS
ls -l /dev/disk/by-id/
```

Check `device` in the disk layout for [adam](../modules/hosts/adam/disko.nix)
or [lilith](../modules/hosts/lilith/disko.nix). It must match the full
`/dev/disk/by-id/...` path for the system disk. On `lilith`, use the Samsung
NVMe. Leave the Intenso Windows drive alone.

If the path differs, edit `modules/hosts/$INSTALL_HOST/disko.nix` in this
checkout before continuing.

## Partition and mount

**Disko erases the entire configured disk.** Check the model and serial
number again before running it. Disko mounts the new system at `/mnt`.

```bash
nix run github:nix-community/disko -- \
    --mode destroy,format,mount --flake ".#${INSTALL_HOST}"
```

## Restore the age key on adam

Skip this step on `lilith`. The server never generates its own key.
Replace `/path/to/key.txt` with the saved key that matches the recipient
in [`.sops.yaml`](../.sops.yaml).

```bash
install -Dm600 -o root -g root /path/to/key.txt /mnt/var/lib/sops-nix/key.txt
```

## Install and reboot

Use the same checkout so the installer sees any disk path changes.

```bash
nixos-install --root /mnt --no-root-passwd --flake ".#${INSTALL_HOST}"
```

Once the install succeeds, unmount the filesystems and reboot.

```bash
umount -Rl /mnt
reboot
```

## Enroll Secure Boot keys on lilith

Test NixOS and Windows with Secure Boot disabled, then put the firmware in
Setup/Custom Mode.

```bash
sudo sbctl status
sudo sbctl create-keys
sudo sbctl verify
```

`create-keys` keeps existing keys. `verify` should show the Limine EFI executable
as signed. Unsigned kernels are expected.

Once you confirm the Limine signature, enroll the keys. Keep the Microsoft
and firmware keys so Windows and the board's firmware components still boot.

```bash
sudo sbctl enroll-keys --microsoft --firmware-builtin
sudo sbctl list-enrolled-keys
sudo sbctl status
```

Enable Secure Boot and reboot. `sudo sbctl status` should report Secure Boot
enabled and Setup Mode disabled. Test both systems again. Back up `/var/lib/sbctl`
securely. It contains private signing keys. Never commit it.

## Root impermanence on lilith

`lilith` rotates its root Btrfs subvolume (`@`) into `old_roots/<mtime>` on
every boot and keeps the last three roots as a rollback safety net (see
[impermanence.nix](../modules/hosts/lilith/impermanence.nix)). Declared system
state lives on `@persist` (`/persist`). Each boot recreates `/tmp` on its own
`@tmp` subvolume, so files written there are excluded from retained roots.

`/home` starts fresh with the root. The original `@home` is mounted at
`/persist/home`. Only paths in the [user allowlist](../modules/hosts/lilith/home-persistence.nix)
are restored from there. Home Manager recreates its managed files. Use
`nixos-rebuild boot` and reboot for the initial migration. Switching live
would change mounts under running applications.

Before rebooting after setting up a new app, close it, copy any new state
you want to keep into the matching path under `/persist/home/zekurio`,
and add the path relative to home to the allowlist. Check for older data
at the destination before copying. Use a directory for apps that replace
their files by renaming them. Preserve private permissions.

Unlisted pre-migration files remain in `/persist/home/zekurio`. This is
live storage, so changes to listed paths also affect older generations
that mount `@home` directly. Recover newer unlisted files from
`old_roots/<mtime>/home/zekurio` within three boots.

To inspect or recover a file from a previous boot, mount the top-level Btrfs
tree (`subvolid=5`):

```bash
sudo mount -o subvolid=5 /dev/disk/by-partlabel/disk-system-root /mnt
ls -la /mnt/old_roots
# ... copy what you need ...
sudo umount /mnt
```
