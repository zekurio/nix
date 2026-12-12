# Manage secrets on adam

From the repository root, open the encrypted file with SOPS.

```bash
sops secrets/adam.yaml
```

Keep plaintext out of `secrets/`. Check the recipients in
[.sops.yaml](../.sops.yaml). Save the encrypted changes and
[deploy to adam](rebuild.md#adam).

## Give Blitzcrank a Firecrawl key

Create a key at [Firecrawl](https://firecrawl.dev) and set
`firecrawl_api_key` in the SOPS editor. Leave `FIRECRAWL_API_KEY` out of
`blitzcrank_env`. The [Blitzcrank module](../modules/homelab/services/blitzcrank/default.nix)
adds it to the environment and restarts the service on deployment.

## Rotate the age key

Back up the old key in 1Password. Keep both recipients until the server
has decrypted the secrets with the new key. Use one Bash session on your
workstation for the following steps.

### Generate a hybrid key

This creates an `age1pq1...` recipient using ML-KEM-768 and X25519.

```bash
umask 077
keydir=$(mktemp -d)
age-keygen -pq -o "$keydir/adam.key"
```

Save the new private key in 1Password for [reinstalls](nixos.md#restore-the-age-key-on-adam).
Add the printed public recipient alongside the old one in `.sops.yaml`.
List both under `age` in the same key group for `adam` so either key works.
Then update the encrypted file.

```bash
sops updatekeys secrets/adam.yaml
```

### Switch keys

Deploy the encrypted file with both recipients before replacing the
server key. Otherwise the running generation still needs the old key.

```bash
cat "$keydir/adam.key" >> ~/.config/sops/age/keys.txt
ssh adam 'sudo install -Dm600 -o root -g root /dev/stdin /var/lib/sops-nix/key.txt' < "$keydir/adam.key"
```

After both copies succeed, remove the temporary key.

```bash
rm "$keydir/adam.key"
rmdir "$keydir"
```

[Rebuild adam](rebuild.md#adam) and restart the secrets service to test
the new key even if the generation has not changed.

```bash
ssh adam 'sudo systemctl restart sops-install-secrets.service'
```

If decryption fails, restore the old key from 1Password
and check the recipients before proceeding.

### Retire the old recipient

Remove the old `age1...` recipient from `.sops.yaml`, then run
`sops updatekeys secrets/adam.yaml` again. Deploy the encrypted changes
and verify decryption once more.
