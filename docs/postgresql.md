# Upgrade PostgreSQL on the servers

[Both servers](../modules/server/postgresql.nix) pin PostgreSQL 18 so their
dump and restore tools match. A new major version changes the data directory
under `/var/lib/postgresql`. **Migrate before switching.** Otherwise NixOS
creates an empty cluster and the applications connect to it.

## Previous migration from 16 to 18

These commands come from adam's upgrade. Before reusing them, check the
backup, data paths, checksums and extensions on each host. Schedule downtime
and identify the clients to stop. Fluxer now runs on shamshel.

On `adam`, use the checkout with the new pin while the old service still runs.
Build the new package and check that both paths point to the expected versions.

```bash
OLD=$(systemctl cat postgresql | grep -om1 '/nix/store/[^/ ]*-postgresql-and-plugins-[0-9.]*')
NEW=$(nix build --no-link --print-out-paths .#nixosConfigurations.adam.config.services.postgresql.finalPackage)
OLDDATA=/var/lib/postgresql/16 NEWDATA=/var/lib/postgresql/18
"$OLD/bin/postgres" --version
"$NEW/bin/postgres" --version
```

Stop the clients first, then PostgreSQL. The old cluster had checksums
disabled, so this example uses `--no-data-checksums`.

```bash
# Stop the current database clients on this host first.
sudo systemctl stop postgresql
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

Check that each application can read its existing data before removing
`$OLDDATA`.
