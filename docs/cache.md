# Manage the Cloudflare R2 binary cache

The shared Nix binary cache at `https://cache.zekurio.me/zekurio` is stored in
the Cloudflare R2 bucket `nix-cache` under the `zekurio/` prefix.

- **Public reads**: `cache.zekurio.me` is attached as an R2 Custom Domain with
  a Flint [AdGuard exception](http://10.0.0.1:3000/#custom_rules)
  (`@@||cache.zekurio.me^$dnsrewrite`) so LAN and WireGuard hosts resolve it
  through Cloudflare instead of `adam`. Keep **Bot fight mode** disabled on
  `zekurio.me` (Cloudflare's Free plan cannot bypass it per hostname, and it
  challenges GitHub Actions runners with HTTP 403).
- **Retention**: Bucket lifecycle rules delete objects after 30 days
  (`expire-30d`) and abort incomplete multipart uploads after 7 days. Each CI
  publish refreshes `zekurio/nix-cache-info` (`WantMassQuery: 1`,
  `Priority: 41`) so it stays valid while builds are publishing.
- **Credentials**: The Ed25519 signing key (`zekurio:...`) and the
  bucket-scoped R2 Account API token (`nix-cache-ci`, Object Read & Write on
  `nix-cache` only) are backed up in 1Password under
  `Nix Binary Cache R2`.

## Rotate GitHub Actions cache credentials

CI workflows in `silo-nix`, `fluxer-nix` and `elster-works/funkbild` push directly to R2 with
`nix copy` over S3 multipart upload. Keep write credentials out of pull
requests.

To rotate the R2 API token, create a replacement Account API token scoped to
**Object Read & Write** on `nix-cache` in Cloudflare R2, update the 1Password
item, push the new values to all three repositories and revoke the old token:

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
