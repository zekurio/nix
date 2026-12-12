# Coding agents and T3 Code

## Sign in on each machine

Run each login as `zekurio`.

| Agent | Sign in |
| --- | --- |
| Claude Code | Start `claude`, then enter `/login` |
| Codex | Run `codex login` |
| opencode | Run `opencode auth login` |

On `adam`, wait until you can end active T3 Code sessions, then run
`sudo systemctl restart t3code.service`.

## Update the agent CLIs

The [daily workflow](../.github/workflows/update-flake-lock.yml) checks upstream
release manifests and updates [versions.json](../modules/home/zekurio/cli/agents/versions.json).
To pick up a release sooner, run the updater from the repository root.

```bash
python3 modules/home/zekurio/cli/agents/update-versions.py
```

To select one version, pass its name and version instead. This example
pins a Codex prerelease.

```bash
python3 modules/home/zekurio/cli/agents/update-versions.py codex=0.178.0-alpha.3
```

[Rebuild the host](rebuild.md) to use the new version. Once `llm-agents`
catches up, Nix uses its cached build again.

## Run the Android emulator

Open T3 Code's Device panel and select `Pixel_9`. T3 Code looks for the SDK
at startup. After the first rebuild with the SDK, reopen the desktop app on
`lilith` or `sachiel`. On `adam`, restart the service as described above.

Home Manager links the [read-only SDK](../modules/home/zekurio/cli/agents/android.nix)
at `~/Android/Sdk` on Linux and `~/Library/Android/sdk` on macOS.
Change SDK packages in Nix. Gradle cannot install them into that directory.

### Check virtualization on Linux

Run `ls -l /dev/kvm`. If the device is missing on `lilith` and the kernel
logs show `SVM disabled (by BIOS)`, open the Gigabyte UEFI settings.
Under Tweaker > Advanced CPU Settings, enable SVM Mode. Reboot and check
`/dev/kvm` again.

### Reset Pixel_9

Home Manager creates the device only when its `.ini` file is missing.
Stop the emulator first. The following command deletes its apps and data.

```bash
rm -r ~/.android/avd/Pixel_9.avd ~/.android/avd/Pixel_9.ini
```

On NixOS, run `sudo systemctl restart home-manager-zekurio.service`.
On macOS, run `nh darwin switch`. Reopen the Device panel and check for
`Pixel_9`.
