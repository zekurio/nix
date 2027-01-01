# Install NixOS on adam or lilith

## Choose the system disk

Get adam's saved age key before installing the server. On lilith, disable
Secure Boot first. Boot the NixOS installer in UEFI mode and open a root shell.

```bash
sudo -i
```

Set `INSTALL_HOST` to `adam` or `lilith`.

```bash
export NIX_CONFIG='experimental-features = nix-command flakes'
nix-shell -p git --run 'git clone https://github.com/zekurio/nix.git /tmp/nix'
cd /tmp/nix
INSTALL_HOST=adam  # or lilith
lsblk -o NAME,SIZE,MODEL,SERIAL,MOUNTPOINTS
ls -l /dev/disk/by-id/
```

Check `device` in the disk layout for [adam](../hosts/adam/disks.nix)
or [lilith](../hosts/lilith/system/disks.nix). It must match the full
`/dev/disk/by-id/...` path for the system disk. On `lilith`, use the Samsung
NVMe. Leave the Intenso Windows drive alone.

If the path differs, edit that file in this checkout before continuing.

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

Unmount the filesystems and reboot only if the install succeeds.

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

## What survives a reboot on lilith

[Each boot](../hosts/lilith/system/impermanence.nix) starts with a fresh
Btrfs root and home directory. System state lives on `@persist` at
`/persist`. The original `@home` mounts at `/persist/home`. Only paths on
the [user allowlist](../hosts/lilith/system/persistence.nix) reappear in
your home directory. Home Manager recreates the files it manages.

For the initial migration, run `nixos-rebuild boot` and reboot. A live switch
would change mounts under running applications. Older generations mount
`@home` directly, so they see changes to the same files.

### Keep a new app's data

Before rebooting:

1. Close the app. Check for older data at the matching path under
   `/persist/home/zekurio`.
2. Copy the files you want to keep there. Preserve their permissions.
3. Add the path relative to your home directory to the allowlist. List the
   directory if the app replaces files by renaming them.
4. [Build the next boot generation](rebuild.md#lilith).

### Recover a missing file

For files that predate the migration, check `/persist/home/zekurio` first.
For newer files, check `old_roots/<mtime>/home/zekurio` on the top-level
Btrfs volume. Only the last three roots survive. They never include `/tmp`,
which has its own `@tmp` subvolume that resets at boot.

```bash
sudo mount -o subvolid=5 /dev/disk/by-partlabel/disk-system-root /mnt
ls -la /mnt/old_roots
# Copy the missing files before unmounting.
sudo umount /mnt
```
