# SSH and commit signing

Each workstation has its own encrypted Ed25519 key at
`~/.ssh/id_ed25519`. Git and Jujutsu use the matching `.pub` file to
choose the key in the agent. Keep both files when moving a home directory.

## Unlock lilith after a cold boot

If the key passphrase matches your login password, PAM unlocks the key
when you sign in through `greetd` or a TTY.

Before a local login, run this from sachiel or the Pixel and enter lilith's
key passphrase at the prompt:

```bash
ssh -t lilith .ssh/unlock
```

The [user agent](../hosts/lilith/system/ssh.nix) runs before graphical
login. It stays running after SSH disconnects and across suspend. Restarting
the agent or rebooting clears the key. To remove the key early, run
`ssh-add -d ~/.ssh/id_ed25519.pub` in a shell on lilith.

## Set up sachiel

Save the key's passphrase to the macOS login Keychain once.

```bash
/usr/bin/ssh-add --apple-use-keychain ~/.ssh/id_ed25519
```

The [login job](../hosts/sachiel/ssh.nix) loads the key for Git
and other programs that use the Apple agent.

## Rotate a workstation key

Register the new public key for authentication and signing on
[GitHub](https://github.com/settings/keys) and
[Tangled](https://tangled.org/settings/keys). Update the
[shared key list](../modules/common/_ssh-keys.nix) for NixOS logins and
commit signatures, Flint's Dropbear keys and Hetzner Cloud's defaults for
new servers.

To verify older signatures, keep the previous signing keys in
`retiredSigningKeys` in the [Git module](../home/git.nix). Set
`valid-before` to the rotation time.

After deploying, keep an existing SSH session open while you test the new
key from a fresh shell on each workstation. `-S none` forces SSH to
authenticate again.

```bash
ssh-add -T ~/.ssh/id_ed25519.pub
ssh -S none -o BatchMode=yes adam hostname
ssh -S none -T git@github.com
ssh -S none -T zekurio.me@tangled.org
```

GitHub prints the account name and exits with status 1 on success.

A [one-shot service](../modules/nixos/user.nix) removes the temporary
`~/.ssh/authorized_keys` link once NixOS has both replacement keys.
