# [![Zekurio's Nix flake](docs/assets/banner.svg)](flake.nix)

I named my machines after the angels in Evangelion. This [flake](flake.nix)
configures three NixOS hosts and a MacBook Air. All but shamshel share
my [Home Manager profile](home/).

[Rebuild a machine](docs/rebuild.md) · [Pi, T3 Code and Android emulators](docs/coding-tools.md) · [CI](https://github.com/zekurio/nix/actions/workflows/check.yml)

## The machines

| Host | Role | Setup | Updates |
| --- | --- | --- | --- |
| [adam](hosts/adam/) | Home server for [Immich, Silo and other services](hosts/adam/default.nix) | [NixOS](docs/nixos.md) | [Sundays at 11:00](docs/rebuild.md#adam) |
| [shamshel](hosts/shamshel/) | Hetzner VPS for [Fluxer](hosts/shamshel/fluxer.nix), WireGuard and the [public proxy](hosts/shamshel/proxy.nix) | [Hetzner](docs/shamshel.md) | [Sundays at 03:00](docs/rebuild.md#shamshel) |
| [lilith](hosts/lilith/) | [Hyprland](hosts/lilith/desktop/) on NixOS, Windows on its own drive | [NixOS](docs/nixos.md) · [Secure Boot](docs/nixos.md#enroll-secure-boot-keys-on-lilith) | [Daily build, next boot](docs/rebuild.md#lilith) |
| [sachiel](hosts/sachiel/) | MacBook Air with nix-darwin and [Homebrew](modules/darwin/homebrew.nix) | [macOS](docs/macos.md) | [By hand](docs/rebuild.md#sachiel) |

## Where things live

| Directory | What it holds |
| --- | --- |
| [hosts/](hosts/) | One directory per machine, with its services in `default.nix` |
| [modules/](modules/) | Shared configuration for `common`, `nixos`, `darwin`, `server` and `homelab` |
| [home/](home/) | Home Manager settings for the shell, Git, SSH, terminals and Pi |
| [packages/](packages/) | Packages that nixpkgs lacks |
| [secrets/](secrets/) | Encrypted with SOPS |

[flake.nix](flake.nix) lists the directories each host loads. `import-tree`
picks up new `.nix` modules there. Prefix helper files with `_` to skip them.
See [AGENTS.md](AGENTS.md) for the conventions.

## Notes for future me

- [Unlock SSH and sign commits on lilith and sachiel](docs/ssh.md)
- [Connect T3 Code to adam, lilith and sachiel](docs/t3code.md)
- [Reach home services over WireGuard and check DNS](docs/dns.md)
- [Edit secrets or rotate adam's age key](docs/secrets.md)
- [Restore adam's quiet hours in Silo and CoolerControl](docs/quiet-hours.md)
- [Manage the Cloudflare R2 binary cache](docs/cache.md)
- [Upgrade PostgreSQL on the servers](docs/postgresql.md)
- [Build and update Material You Termux on the Pixel](docs/termux.md)
