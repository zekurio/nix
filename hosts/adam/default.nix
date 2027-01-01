# Home server: the homelab and the media stack.
{pkgs, ...}: {
  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "adam";
  # DO NOT TOUCH THIS
  system.stateVersion = "25.05";

  services.homelab = {
    blitzcrank.enable = true;
    configarr.enable = true;
    coolercontrol.enable = true;
    funkbild.enable = true;
    immich.enable = true;
    mail-mcp.enable = true;
    mediaCleanup.enable = true;
    mediaShare.enable = true;
    orianna.enable = true;
    papra.enable = true;
    pocket-id.enable = true;
    prowlarr.enable = true;
    qbittorrent.enable = true;
    radarr.enable = true;
    sabnzbd.enable = true;
    silo.enable = true;
    sonarr.enable = true;
    syncthing.enable = true;
    t3code.enable = true;
    # Paused by the group; the world stays in /var/lib/valheim for when it
    # resumes. Its settings are in valheim.nix.
    valheim.enable = false;
  };

  environment.systemPackages = [
    pkgs.kitty.terminfo
    pkgs.lsof
  ];
}
