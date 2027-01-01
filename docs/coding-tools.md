# Pi, T3 Code and Android emulators

[Home Manager](../home/agents/default.nix) installs Pi on adam, lilith and
sachiel. Use [T3 Code](t3code.md) to work from a desktop or browser.

## Sign in to Pi with ChatGPT

After [rebuilding](rebuild.md), run `pi` as `zekurio` on each machine you use.

1. Enter `/login openai`, choose **Sign in with ChatGPT** and complete the
   browser sign-in.
2. Enter `/model` and select an OpenAI model. Press Ctrl+S to save it for
   new sessions.

Home Manager sets `openai` as the default provider. Pi stores the login in
`~/.pi/agent/auth.json`. On `lilith`, use `/model` to switch to a loaded
Strata model for a local session.

Use `/fast` or `/daybreak` for the current session. Run `/daybreak models`
to see which models need approval. Compare the request and OpenAI's response
in the footer.

## Run Pi on adam or lilith

After signing in on the remote host, use [`pi-ssh`](../home/agents/pi-ssh.nu)
in Nushell on a workstation or the [Pixel](termux.md#pi-over-ssh).
Connect [WireGuard](dns.md#connect-a-device) when away from home.

```nu
pi-ssh adam nix
pi-ssh -c adam nix
pi-ssh lilith nix
```

The first command starts Pi in adam's `~/Git/nix`. The second continues
the latest session in that directory, even from another device. The third
uses lilith's checkout and session history instead. After a cold boot,
[unlock lilith](ssh.md#unlock-lilith-after-a-cold-boot) for Git access.

Closing SSH can interrupt a running task. For browser access or work that
needs to keep running after you disconnect, use [T3 Code](t3code.md).

## Search the web

Put the Firecrawl API key alone on one line in `~/.pi/agent/firecrawl.key`
on each machine that needs search. Set the file mode to `0600` and run
`/reload` in Pi. If set, `FIRECRAWL_API_KEY` takes precedence.

The [Firecrawl extension](https://github.com/zekurio/agent-stuff/tree/main/extensions/firecrawl)
provides `web_search` for results and `web_extract` for reading pages.
Keep the key out of the flake and the Nix store.

## Control desktop apps

On lilith and sachiel, [Home Manager](../home/agents/desktop-control.nix)
registers three MCP servers in Pi and Zed. Zavora controls the local desktop,
`browse` uses open Helium tabs and `1password` manages developer environments.
Run `/mcp` in Pi to check the connections.

- On `lilith`, log out and back in first so the session picks up the
  `ydotool` group and `YDOTOOL_SOCKET`. Run `id -nG` and
  `systemctl is-active ydotoold` to check the group and service.
  Any process in that group can inject keyboard and mouse input.
- On `sachiel`, run `xcode-select -p` to check for the Command Line Tools.
  If missing, run `xcode-select --install` so Zavora can compile its helpers.
  Ask the agent to run the `zavora` server's `doctor` tool. In System
  Settings → Privacy & Security, grant Screen Recording and Accessibility
  to the process it identifies. Different launchers may need separate grants.

Ask the agent to list displays and windows before trying a click. Only let
one agent drive the desktop at a time.

## Update Pi and the Linux builds of T3 Code

The [daily workflow](../.github/workflows/update-flake-lock.yml) updates
`llm-agents` in [flake.lock](../flake.lock). To pick up a newer build sooner,
bump that input from the repository root and [rebuild the host](rebuild.md).

```bash
nix flake update llm-agents
```

## Run the Android emulator

Home Manager links the [read-only SDK](../home/agents/android.nix)
at `~/Android/Sdk` on Linux and `~/Library/Android/sdk` on macOS.
Change SDK packages in Nix. Gradle cannot install them into that directory.

List the devices and start the Pixel emulator:

```bash
"$ANDROID_HOME/emulator/emulator" -list-avds
"$ANDROID_HOME/emulator/emulator" -avd Pixel_9
```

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
On macOS, run `nh darwin switch`. Run `"$ANDROID_HOME/emulator/emulator" -list-avds`
to check for `Pixel_9`.
