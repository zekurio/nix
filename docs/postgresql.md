# Upgrade PostgreSQL on adam

[The host configuration](../modules/hosts/adam/postgresql.nix) pins PostgreSQL
18. A major version change points PostgreSQL at a different directory under
`/var/lib/postgresql`. **Migrate before switching.** Otherwise NixOS creates
an empty cluster and the applications connect to it.

## Previous migration from 16 to 18

These commands record the upgrade on `adam`. For a future upgrade, check the
running version, data directories, checksum setting and required extensions
before adapting them. Allow downtime and verify your backup first.

On `adam`, use the checkout with the new pin while the old service still runs.
Build the new package and check that both paths point to the expected versions.

```bash
OLD=$(systemctl cat postgresql | grep -om1 '/nix/store/[^/ ]*-postgresql-and-plugins-[0-9.]*')
NEW=$(nix build --no-link --print-out-paths .#nixosConfigurations.adam.config.services.postgresql.finalPackage)
OLDDATA=/var/lib/postgresql/16 NEWDATA=/var/lib/postgresql/18
"$OLD/bin/postgres" --version
"$NEW/bin/postgres" --version
```

Stop the database clients and PostgreSQL. The old cluster had checksums
disabled, so the new cluster needs the same setting.

```bash
sudo systemctl stop immich-server immich-machine-learning funkbild-server fluxer.target atticd postgresql
sudo install -d -m 0700 -o postgres -g postgres "$NEWDATA"
sudo -u postgres "$NEW/bin/initdb" -U postgres --no-data-checksums -D "$NEWDATA"
sudo -u postgres env -C "$NEWDATA" "$NEW/bin/pg_upgrade" -U postgres \
  --old-datadir "$OLDDATA" --new-datadir "$NEWDATA" \
  --old-bindir "$OLD/bin" --new-bindir "$NEW/bin" \
  --old-options "-c config_file=$OLDDATA/postgresql.conf" \
  --new-options "-c shared_preload_libraries=vchord"
```

If `pg_upgrade` fails, keep both directories and inspect its logs before
switching. After it succeeds, [switch to the new configuration](rebuild.md#adam)
and refresh the planner statistics.

```bash
sudo -u postgres vacuumdb --all --analyze-in-stages
```

Check that Immich, Fluxer, Funkbild and Attic can read their existing data
before removing the old directory in `$OLDDATA`.
