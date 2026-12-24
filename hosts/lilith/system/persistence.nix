{config, ...}: let
  home = config.users.users.zekurio.home;
  private = directory: {
    inherit directory;
    mode = "0700";
  };
in {
  preservation.preserveAt."/persist".users.zekurio = {
    directories = [
      # Personal files and project trees
      "Bilder"
      "Dokumente"
      "Downloads"
      "Musik"
      "Projekte"
      "Schreibtisch"
      "Videos"
      "Vorlagen"
      # NixOS generates an invalid systemd mount name for the non-ASCII Ö.
      {
        directory = "Öffentlich";
        createLinkTarget = true;
        how = "symlink";
      }
      "Git"
      "Games"
      "Android"
      "go"

      # Credentials and device identities
      (private ".ssh")
      ".config/1Password"
      (private ".config/op")
      {
        directory = ".config/gh";
        mode = "0751";
      }
      ".config/sops"
      ".config/.wrangler"
      (private ".local/share/keyrings")

      # Desktop, audio and sync
      (private ".cache/dms")
      (private ".config/dconf")
      ".config/dms"
      ".config/dfiles"
      ".config/gtk-3.0"
      ".config/gtk-4.0"
      ".config/hypr"
      ".config/kitty"
      ".config/OpenRGB"
      (private ".config/gpu-screen-recorder")
      (private ".config/Mullvad VPN")
      ".config/qtengine"
      ".local/share/applications"
      ".local/share/color-schemes"
      ".local/share/icons"
      ".local/share/themes"
      (private ".local/share/xdg-desktop-portal")
      (private ".local/state/dms")
      ".local/state/dfiles"
      (private ".local/state/gsr-ui")
      ".local/state/hyprland"
      (private ".local/state/wireplumber")
      (private ".local/state/syncthing")

      # Browsers and desktop apps
      ".config/net.imput.helium"
      (private ".config/fluxer")
      ".config/legcord"
      ".config/sonora"
      ".local/share/sonora"
      ".local/state/sonora"
      (private ".config/lumen")

      # Shell history, profiles and installed tools
      ".local/bin"
      ".config/nushell"
      ".local/share/nushell"
      ".local/share/zoxide"
      ".local/share/direnv"
      ".local/share/nix"
      ".local/state/nix"
      ".local/state/home-manager"
      {
        directory = ".local/state/gh";
        mode = "0751";
      }
      ".local/share/pnpm"
      ".local/state/pnpm"

      # Editors, agents and paired clients
      (private ".agent-device")
      ".agents"
      ".claude"
      ".codex"
      (private ".computer-use-mcp")
      ".gemini"
      ".pi"
      ".t3"
      (private ".config/antigravity")
      ".config/browse"
      (private ".config/github-copilot")
      ".config/opencode"
      ".config/strata"
      (private ".config/t3code-v2")
      ".config/zed"
      (private ".local/share/browse")
      ".local/share/opencode"
      ".local/share/strata"
      ".local/share/zed"
      (private ".local/state/browse")
      ".local/state/opencode"
      ".local/state/strata"

      # SDKs, build tools and expensive downloads
      {
        directory = ".android";
        mode = "0750";
      }
      ".bun"
      ".cargo"
      ".gradle"
      (private ".local/share/pixel-termux")
      (private ".local/state/pixel-termux")
      ".cache/PengVIn"
      ".cache/nix"
      ".cache/strata"
      ".cache/umu"
      ".cache/winetricks"

      # Games, launchers, saves and creative tools
      ".steam"
      ".config/PengVIn"
      ".config/godot"
      (private ".config/heroic")
      ".config/faugus-launcher"
      (private ".config/r2modman")
      ".config/r2modmanPlus-local"
      ".config/unity3d"
      ".local/share/PengVIn"
      (private ".local/share/Steam")
      ".local/share/PrismLauncher"
      ".local/share/faugus-launcher"
      (private ".local/share/flatpak")
      ".local/share/flint3-backups"
      ".local/share/godot"
      ".local/share/umu"
      ".local/share/valheim-save-backups"
      ".local/state/Heroic"
      ".local/state/PengVIn"
      ".local/state/faugus-launcher"
    ];
    files =
      map (file: {
        inherit file;
        how = "symlink";
        mode = "0600";
      }) [
        ".bash_history"
        ".claude.json"
        ".emulator_console_auth_token"
        ".config/user-dirs.dirs"
        ".config/user-dirs.locale"
      ];
  };

  systemd.tmpfiles.rules = [
    "L ${home}/.nix-profile - - - - .local/state/nix/profiles/profile"
    "L ${home}/.icons - - - - .local/share/icons"
  ];
}
