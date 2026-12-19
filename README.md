# [![Zekurio's Nix flake](docs/assets/banner.svg)](flake.nix)

I borrowed the hostnames from Evangelion. The [flake](flake.nix) keeps my
[Home Manager setup](modules/home/zekurio/) in sync across three NixOS hosts
and a MacBook Air.

[Rebuild a machine](docs/rebuild.md) · [Set up coding agents and Android emulators](docs/coding-tools.md) · [CI](https://github.com/zekurio/nix/actions/workflows/check.yml)

## The machines

| Host | What I run | Setup | Updates |
| --- | --- | --- | --- |
| [adam](modules/hosts/adam/) | NixOS home server for [Immich, T3 Code and the rest of the homelab](modules/hosts/adam/services.nix) | [NixOS](docs/nixos.md) | [Sundays at 03:00](docs/rebuild.md#adam) |
| [shamshel](modules/hosts/shamshel/) | Hetzner Cloud NixOS VPS for [Fluxer](modules/hosts/shamshel/services.nix) | [Hetzner + migration](docs/shamshel.md) | [Sundays at 03:00](docs/rebuild.md#shamshel) |
| [lilith](modules/hosts/lilith/) | [Hyprland](modules/hosts/lilith/hyprland.nix) on NixOS, Windows on its own drive | [NixOS](docs/nixos.md) · [Secure Boot](docs/nixos.md#enroll-secure-boot-keys-on-lilith) | [Daily build, next boot](docs/rebuild.md#lilith) |
| [sachiel](modules/hosts/sachiel/) | MacBook Air with nix-darwin and [Homebrew](modules/darwin/homebrew.nix) | [macOS](docs/macos.md) | [By hand](docs/rebuild.md#sachiel) |

## Notes for future me

- [Unlock SSH and sign commits on Lilith and Sachiel](docs/ssh.md)
- [Give a private service the same hostname at home and on WireGuard](docs/dns.md)
- [Edit secrets, set up Firecrawl or rotate adam's age key](docs/secrets.md)
- [Manage the Cloudflare R2 binary cache](docs/cache.md)
- [Migrate PostgreSQL before switching to a new major version](docs/postgresql.md)
- [Build and update Material You Termux on the Pixel](docs/termux.md)
