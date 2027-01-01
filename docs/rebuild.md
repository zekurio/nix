# Rebuild a host

The [daily workflow](../.github/workflows/update-flake-lock.yml) updates
`flake.lock` on `main`. All three NixOS hosts build from that branch on a timer.
The schedules below use Vienna time. None of the timers reboots the machine.

On lilith and sachiel, `nh` builds from `~/Git/nix`. Stage new files first
so the Git flake includes them.

## adam

The server switches to `main` on Sundays at 11:00. To deploy sooner, push
the changes to `main` and start the same service over SSH.

```bash
ssh adam 'sudo systemctl start --no-block nixos-upgrade.service'
ssh adam 'journalctl -fu nixos-upgrade.service'
```

Press Ctrl+C to stop following the log. Reboot by hand for a new kernel.
If the build hits the [unit's resource limits](../hosts/adam/limits.nix),
build on another machine and push the result to the cache.

To bypass the unit's limits in an emergency, rebuild directly.

```bash
ssh adam 'nixos-rebuild switch --flake github:zekurio/nix/main#adam --sudo'
```

## shamshel

`shamshel` switches to `main` on Sundays at 03:00. Push changes
to `main` and trigger the upgrade unit to deploy sooner.

```bash
ssh shamshel 'sudo systemctl start --no-block nixos-upgrade.service'
ssh shamshel 'journalctl -fu nixos-upgrade.service'
```

To bypass the unit's limits in an emergency, rebuild directly.

```bash
ssh shamshel 'nixos-rebuild switch --flake github:zekurio/nix/main#shamshel --sudo'
```

## lilith

To apply local changes now, run `nh os switch`. To wait until the next
reboot, run `nh os boot`.

The daily build sets `main` as the boot default and leaves the running
session alone. If it runs after a local switch, the next reboot starts
`main`. Your unpushed edits stay in the checkout.

If `nh` is unavailable, keep the `path:` prefix so root can read the checkout.

```bash
sudo nixos-rebuild switch --flake path:/home/zekurio/Git/nix#lilith
```

## sachiel

Pull the latest changes and switch manually. Skip the pull when testing
local edits.

```bash
cd ~/Git/nix
git pull
nh darwin switch
```

If `nh` is unavailable, use the same checkout directly.

```bash
sudo darwin-rebuild switch --flake path:/Users/zekurio/Git/nix#sachiel
```
