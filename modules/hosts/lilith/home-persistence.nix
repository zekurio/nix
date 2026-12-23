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
      (private ".1password")
      ".aws"
      (private ".gnupg")
      (private ".pki")
      (private ".ssh")
      ".config/1Password"
      (private ".config/op")
      {
        directory = ".config/gh";
        mode = "0751";
      }
      ".config/sops"
      ".config/cloudflare"
      ".config/.wrangler"
      (private ".local/share/keyrings")
      ".local/share/kwalletd"
      (private ".local/share/pki")
      (private ".local/state/ssh-migration")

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
      (private ".mozilla")
      ".config/net.imput.helium"
      (private ".config/net.imput.helium-headless")
      (private ".config/chromium")
      (private ".config/google-chrome")
      (private ".config/BraveSoftware")
      ".config/mozilla"
      (private ".config/fluxer")
      ".config/legcord"
      (private ".config/vesktop")
      ".config/feishin"
      ".config/sonora"
      ".local/share/sonora"
      ".local/state/sonora"
      (private ".config/lumen")
      ".config/alloysync"
      ".local/share/alloysync"
      (private ".config/dev.zekurio.alloy")
      ".local/share/dev.zekurio.alloy"
      ".config/matinee-desktop"
      ".local/share/matinee-desktop"
      ".local/share/io.github.zekurio.matinee"
      ".local/share/local-mail"
      ".local/share/contacts"

      # Shell history, profiles and installed tools
      (private ".atuin")
      ".nix-defexpr"
      ".local/bin"
      (private ".config/atuin")
      ".config/nushell"
      (private ".local/share/atuin")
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
      (private ".copilot")
      ".gemini"
      ".pi"
      ".t3"
      (private ".config/Codex")
      (private ".config/antigravity")
      ".config/browse"
      (private ".config/github-copilot")
      ".config/opencode"
      ".config/strata"
      (private ".config/t3code-v2")
      ".config/zed"
      (private ".local/share/browse")
      ".local/share/claude"
      ".local/share/opencode"
      ".local/share/strata"
      ".local/share/zed"
      (private ".local/state/browse")
      ".local/state/claude"
      ".local/state/codex"
      ".local/state/opencode"
      ".local/state/strata"

      # SDKs, build tools and expensive downloads
      {
        directory = ".android";
        mode = "0750";
      }
      ".aspnet"
      ".bun"
      ".cargo"
      ".dotnet"
      ".gradle"
      ".nuget"
      ".pub-cache"
      (private ".local/share/pixel-termux")
      (private ".local/state/pixel-termux")
      ".cache/codex-runtimes"
      ".cache/ms-playwright"
      ".cache/nix"
      ".cache/strata"
      ".cache/umu"
      ".cache/winetricks"

      # Games, launchers, saves and creative tools
      ".steam"
      ".var"
      ".config/blender"
      ".config/godot"
      (private ".config/heroic")
      ".config/faugus-launcher"
      (private ".config/r2modman")
      ".config/r2modmanPlus-local"
      ".config/unity3d"
      (private ".local/share/Steam")
      ".local/share/PrismLauncher"
      ".local/share/faugus-launcher"
      (private ".local/share/flatpak")
      ".local/share/flint3-backups"
      ".local/share/godot"
      ".local/share/umu"
      ".local/share/valheim-save-backups"
      ".local/state/Heroic"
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
