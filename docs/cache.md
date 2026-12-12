# Renew GitHub Actions cache tokens

Once a year, replace `ATTIC_TOKEN` in `silo-nix`, `fluxer-nix` and `alloy`.
Run this in Bash with SSH access to `adam`, passwordless sudo for
`atticd-atticadm` and permission to set GitHub Actions secrets in each repo.
The pipe sends each token directly to `gh`.
Each token can read and push to the shared cache. Keep it out of pull requests.

```bash
set -eo pipefail
for repo in silo-nix fluxer-nix alloy; do
  ssh -T adam "cd /tmp && sudo -n atticd-atticadm make-token --sub github-$repo --validity 1y --pull zekurio --push zekurio" |
    tr -d '\r\n' | gh secret set ATTIC_TOKEN --repo "zekurio/$repo"
done
```
