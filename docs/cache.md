# Manage the Cloudflare R2 binary cache

Nix reads `https://cache.zekurio.me/zekurio` from the `zekurio/` prefix
in the Cloudflare R2 bucket `nix-cache`. CI in the three repositories below
publishes builds with `nix copy` over S3. Keep write credentials out of
pull requests.

## If reads fail

- If the hostname resolves to adam, check the [AdGuard exception](http://10.0.0.1:3000/#custom_rules)
  on Flint. `@@||cache.zekurio.me^$dnsrewrite` lets LAN and WireGuard clients
  reach the R2 custom domain.
- If GitHub Actions gets HTTP 403, check that Bot Fight Mode is off for
  `zekurio.me`. Cloudflare's Free plan has no per-hostname bypass.

The `expire-30d` rule deletes objects after 30 days. R2 also aborts incomplete
multipart uploads after seven days. Each publish refreshes
`zekurio/nix-cache-info` with `WantMassQuery: 1` and `Priority: 41`.

## Rotate the R2 token

Create a replacement for the `nix-cache-ci` account API token. Grant
**Object Read & Write** on `nix-cache` only. Update the access key ID and
secret in the 1Password item `Nix Binary Cache R2`. The same item holds the
Ed25519 signing key. Leave that key unchanged.

Run this in Bash to copy the credentials to GitHub Actions. Verify a publish
in each repository before revoking the old token.

```bash
set -euo pipefail
for repo in zekurio/silo-nix zekurio/fluxer-nix elster-works/funkbild; do
  op read 'op://Personal/Nix Binary Cache R2/access_key_id' |
    tr -d '\r\n' | gh secret set R2_ACCESS_KEY_ID --repo "$repo"
  op read 'op://Personal/Nix Binary Cache R2/secret_access_key' |
    tr -d '\r\n' | gh secret set R2_SECRET_ACCESS_KEY --repo "$repo"
  op read 'op://Personal/Nix Binary Cache R2/signing_key' |
    tr -d '\r\n' | gh secret set NIX_SIGNING_KEY --repo "$repo"
done
```
