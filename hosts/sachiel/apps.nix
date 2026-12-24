# GUI apps come from Homebrew (modules/darwin/homebrew.nix). Removing one here
# also deletes its app data on the next switch.
{pkgs, ...}: {
  homebrew.casks = [
    # Communication
    "fluxer"
    "legcord"
    "signal"

    # Desktop
    "1password"
    "helium-browser"
    "notion"

    # Development
    "ghostty"
    "t3-code"
    "zed"

    # Games
    "prismlauncher"
    "steam"

    # Media
    "iina"
    "sonora"

    # Networking
    "mullvad-vpn"
  ];
  homebrew.masApps.WireGuard = 1451685025;

  # Ghostty's font.
  fonts.packages = [pkgs.nerd-fonts.fira-code];

  environment.systemPackages = with pkgs; [
    macmon
    openssh
    python3
    rustup
    uv
    yubikey-manager
  ];
}
