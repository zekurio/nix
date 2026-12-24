# Working on this flake

Work directly on `main`. Do not create branches. Check `git status --short`
before editing and preserve unrelated changes, including staged work.
Update flake inputs only when the task requires it.

## Choose where the change belongs

Use the narrowest scope that covers the affected machines. Check a nearby
module for the local pattern. The host table in [flake.nix](flake.nix) lists
the directories each host loads.

| Scope | Directory |
| --- | --- |
| One machine | `hosts/<name>/` |
| Homelab services, on whichever server enables them | `modules/homelab/` |
| Both servers, adam and shamshel | `modules/server/` |
| All NixOS hosts | `modules/nixos/` |
| nix-darwin | `modules/darwin/` |
| System options available on both platforms | `modules/common/` |
| Home Manager profile exported as `homeModules.zekurio` | `home/` |
| Packages | `packages/` |

A host's `default.nix` holds its identity and what it runs. On the servers,
`limits.nix` divides the machine's memory and disk.

Keep the README as an introduction and index. Put manual procedures in
`docs/` and link them from the README. Explain surprising behavior next to
the code. Skip module READMEs and comments that repeat assignments.

## Write a module

- Name each file for one concern. `import-tree` discovers every `.nix` file
  below a host's directories. Keep local modules out of `imports` and avoid
  catch-all files.
- Start with a single file. Make it a directory with a `default.nix` once it
  needs scripts or other files beside it.
- Take `inputs` from the module arguments. Import a third-party module in the
  file that configures it.
- Put a package expression in `packages/` and load it with `pkgs.callPackage`.
  A `.nix` file that is not a module but has to sit among them needs an
  underscore prefix, which keeps it out of module discovery.
- Add an option only when hosts need different values or another module reads
  it. Otherwise write the value where it is used.
- Share values through options, as in [domains.nix](modules/homelab/domains.nix).
  Use `modules.*` for shared host features and `services.homelab.<name>` for
  homelab services.
- Use `lib.mkBefore` or `lib.mkAfter` for ordering and `lib.mkDefault` for a
  fallback. Explain why the override is needed. Avoid nested imports to
  influence merge order.
- Add substituters only to the literal `nixConfig` in `flake.nix`.
  [The system configuration](modules/common/nix.nix) reads it directly.

## Add a homelab service

Write `modules/homelab/<name>.nix` with an `enable` option, then enable it in
the server's `default.nix`. [papra.nix](modules/homelab/papra.nix) shows the
usual parts. The module owns everything about its service:

- Memory and CPU limits, in the unit's `serviceConfig`.
- Its virtual host, `services.homelab.caddy.virtualHosts.<name>`. Keep the
  private default unless public access is intended. If a private service
  shares a public domain, restrict its paths with an `@blocked` matcher in
  `extraConfig`.
- Its ZFS dataset, `services.homelab.datasets.<name>`, with a quota and a
  snapshot policy. See [datasets.nix](modules/homelab/datasets.nix).
- Its unit in `services.homelab.adminPasswordUnits` if it provisions a login
  from the shared admin password.

## Handle secrets

Edit `secrets/<host>.yaml` only with `sops`. Never read or write plaintext
under `secrets/`. Host recipients live in [`.sops.yaml`](.sops.yaml).

Declare each secret in the consuming module. Name it after its owner, for
example `radarr_api_key`. Keep YAML keys and Nix names identical. Rename
both and all references together instead of adding a `key` alias.

- Store a raw value for a shared credential or an option that reads a file.
- Use `<service>_env` for one service's `EnvironmentFile`.
- Use `sops.templates` to assemble an environment or config file from secrets.

## Make temporary fixes expire

CI treats evaluation warnings as errors so the scheduled lock update catches
stale workarounds. Use `lib.warnIf` and name the file or override to remove.

- For a fix tied to one release, warn when the upstream version changes.
- For a temporary version bump, warn when the unmodified package catches up.
  In an overlay, use `lib.warnIf (lib.versionAtLeast prev.foo.version pinnedVersion)`.
  Include both versions in the warning.

## Add a host

Create `hosts/<name>/` and add a line to the host table in `flake.nix`. The
CI check picks it up from there. A host with secrets also needs
`secrets/<name>.yaml` and a rule in `.sops.yaml`.

## Verify the change

Stage new and renamed files before evaluation. Git flakes omit untracked
files. For code changes, run the formatter and the [CI check](.github/workflows/check.yml).

```bash
nix fmt
nix flake check --accept-flake-config --option abort-on-warn true
```

Build a host only when the change needs verification beyond evaluation and
the flake tests. For documentation changes, check local links and examples.

Review `git diff origin/main` for unintended changes. Report which checks ran
and any failures or gaps. When committing, use `type(scope): summary` with
an optional scope. Use `feat`, `fix`, `docs`, `chore`, `refactor` or `test`.
