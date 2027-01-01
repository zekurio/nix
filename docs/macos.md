# Set up sachiel on macOS

Use the upstream multi-user installer. This setup expects nix-darwin to
manage Nix, which conflicts with Determinate Nix.

```bash
sh <(curl -L https://nixos.org/nix/install)
```

Open a new shell as `zekurio`. Register your SSH key with GitHub before
cloning, or use the HTTPS clone URL.

```bash
git clone git@github.com:zekurio/nix.git ~/Git/nix
sudo nix --extra-experimental-features 'nix-command flakes' \
    run nix-darwin/master#darwin-rebuild -- switch \
    --flake path:/Users/zekurio/Git/nix#sachiel
```

## Update Homebrew

On the first switch, nix-darwin moves any existing mutable taps to
`/opt/homebrew/Library/Taps.before-nix`. If that backup already exists,
inspect it and move it aside before retrying.

To refresh the [pinned taps](../flake.nix), update their inputs and switch.

```bash
cd ~/Git/nix
nix flake update homebrew-core homebrew-cask homebrew-tap
nh darwin switch
```

To upgrade an installed app, run `brew upgrade --cask <name>`.
For routine system updates, follow [the rebuild guide](rebuild.md#sachiel).
