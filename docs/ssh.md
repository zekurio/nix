# SSH and commit signing

Lilith and Sachiel each use their own encrypted Ed25519 key at
`~/.ssh/id_ed25519`. Git and Jujutsu use the matching `.pub` file to
choose the key in the agent. Keep both files when moving a home directory.

## Unlock Lilith after a cold boot

Local `greetd` and TTY logins unlock `~/.ssh/id_ed25519` into the user agent
automatically via PAM when its passphrase matches the login password.

To unlock headless from Sachiel or the Pixel before a local login, run this
once and enter Lilith's key passphrase in the terminal.

```bash
ssh -t lilith .ssh/unlock
```

The [user agent](../modules/hosts/lilith/ssh.nix) runs before graphical
login. It stays running after SSH disconnects and across suspend. Restarting
the agent or rebooting clears the key. To remove the key early, run
`ssh-add -d ~/.ssh/id_ed25519.pub` in a local Lilith shell.

## Set up Sachiel

Save the key's passphrase to the macOS login Keychain once.

```bash
/usr/bin/ssh-add --apple-use-keychain ~/.ssh/id_ed25519
```

The [login job](../modules/hosts/sachiel/ssh.nix) loads the key for Git
and other programs that use the Apple agent.

## Check access after a key rotation

Run these checks in a fresh shell on each workstation. Disabling connection
sharing for the test forces a new authentication.

```bash
ssh-add -T ~/.ssh/id_ed25519.pub
ssh -S none -o BatchMode=yes adam hostname
ssh -S none -T git@github.com
ssh -S none -T zekurio.me@tangled.org
```

GitHub prints the account name and exits with status 1 on successful SSH
authentication. Register the public key for both authentication and signing
on [GitHub](https://github.com/settings/keys) and
[Tangled](https://tangled.org/settings/keys).

Update the [NixOS login keys](../modules/nixos/ssh/default.nix) and Flint's
Dropbear keys separately. Rotate the defaults in Hetzner Cloud for new
servers. Move the previous signing keys to `retiredSigningKeys` in the
[Git module](../modules/home/zekurio/git/default.nix) and set their
`valid-before` cutoff to the rotation time for historical verification.

The temporary `~/.ssh/authorized_keys` link on each NixOS machine
is removed by a [one-shot service](../modules/nixos/users/zekurio.nix) once its
managed login keys contain both replacements.
