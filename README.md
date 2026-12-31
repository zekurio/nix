# [![Zekurio's Nix flake](docs/assets/banner.svg)](flake.nix)

I borrowed the hostnames from Evangelion. The [flake](flake.nix) keeps my
[Home Manager setup](home/) in sync across three NixOS hosts
and a MacBook Air.

[Rebuild a machine](docs/rebuild.md) · [Set up Pi and Android emulators](docs/coding-tools.md) · [CI](https://github.com/zekurio/nix/actions/workflows/check.yml)

## The machines

| Host | What I run | Setup | Updates |
| --- | --- | --- | --- |
| [adam](hosts/adam/) | NixOS home server for [Immich and the rest of the homelab](hosts/adam/default.nix) | [NixOS](docs/nixos.md) | [Sundays at 11:00](docs/rebuild.md#adam) |
| [shamshel](hosts/shamshel/) | Hetzner Cloud NixOS VPS for [Fluxer](hosts/shamshel/fluxer.nix) | [Hetzner + migration](docs/shamshel.md) | [Sundays at 03:00](docs/rebuild.md#shamshel) |
| [lilith](hosts/lilith/) | [Hyprland](hosts/lilith/desktop/) on NixOS, Windows on its own drive | [NixOS](docs/nixos.md) · [Secure Boot](docs/nixos.md#enroll-secure-boot-keys-on-lilith) | [Daily build, next boot](docs/rebuild.md#lilith) |
| [sachiel](hosts/sachiel/) | MacBook Air with nix-darwin and [Homebrew](modules/darwin/homebrew.nix) | [macOS](docs/macos.md) | [By hand](docs/rebuild.md#sachiel) |

## Where things live

| Directory | What it holds |
| --- | --- |
| [hosts/](hosts/) | One directory per machine. Its `default.nix` says what the machine is and runs |
| [modules/](modules/) | What machines share: `common`, `nixos`, `darwin`, `server` and `homelab` |
| [home/](home/) | Home Manager settings for the shell, Git, SSH, terminals and Pi |
| [packages/](packages/) | Packages that nixpkgs lacks |
| [secrets/](secrets/) | Encrypted with SOPS |

The table of hosts in [flake.nix](flake.nix) lists the directories each one
loads. Every `.nix` file below them is a module, so a new file needs no
import. [AGENTS.md](AGENTS.md) has the conventions.

## Notes for future me

- [Unlock SSH and sign commits on Lilith and Sachiel](docs/ssh.md)
- [Connect Lilith to Paseo and match its Dux wallpaper](docs/paseo.md)
- [Give a private service the same hostname at home and on WireGuard](docs/dns.md)
- [Edit secrets or rotate adam's age key](docs/secrets.md)
- [Restore adam's quiet hours in Silo and CoolerControl](docs/quiet-hours.md)
- [Manage the Cloudflare R2 binary cache](docs/cache.md)
- [Migrate PostgreSQL before switching to a new major version](docs/postgresql.md)
- [Build and update Material You Termux on the Pixel](docs/termux.md)
