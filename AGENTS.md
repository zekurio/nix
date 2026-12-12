# Working on this flake

Work directly on `main`. Do not create branches. Check `git status --short`
before editing and preserve unrelated changes, including staged work.
Update flake inputs only when the task requires it.

## Choose where the change belongs

Use the narrowest scope that covers the affected machines. Check a nearby
module for the local pattern. [flake.nix](flake.nix) defines which hosts
import each directory.

| Scope | Directory |
| --- | --- |
| One machine | `modules/hosts/adam/`, `modules/hosts/lilith/` or `modules/hosts/sachiel/` |
| Homelab services on adam | `modules/homelab/` |
| Both NixOS hosts | `modules/nixos/` |
| nix-darwin | `modules/darwin/` |
| System options available on both platforms | `modules/common/` |
| Home Manager profile exported as `homeModules.zekurio` | `modules/home/zekurio/` |

Keep the README as an introduction and index. Put manual procedures in
`docs/` and link them from the README. Explain surprising behavior next to
the code. Skip module READMEs and comments that repeat assignments.

## Write a module

- Name each file for one concern. `import-tree` discovers modules automatically.
  Keep local modules out of `imports` and avoid catch-all files.
- Take `inputs` from the module arguments. Import a third-party module in the
  file that configures it. For a local package, use an underscore-prefixed
  expression such as `pkgs.callPackage ./_foo.nix {}`. The prefix keeps it
  out of module discovery.
- Share values through options, as in [domains.nix](modules/homelab/domains.nix).
  Use `modules.*` for shared host features and `services.homelab.<name>` for
  homelab services.
- Use `lib.mkBefore` or `lib.mkAfter` for ordering and `lib.mkDefault` for a
  fallback. Explain why the override is needed. Avoid nested imports to
  influence merge order.
- Add substituters only to the literal `nixConfig` in `flake.nix`.
  [The system configuration](modules/common/nix.nix) reads it directly.

## Expose a service

Declare `services.homelab.caddy.virtualHosts.<name>` in the service module.
Keep the private default unless public access is intended. If a private
service shares a public domain, restrict its paths with an `@blocked`
matcher in `extraConfig`.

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
