# Home server: the homelab, the media stack and T3 Code.
{pkgs, ...}: {
  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "adam";
  # DO NOT TOUCH THIS
  system.stateVersion = "25.05";

  services.homelab = {
    blitzcrank = {
      enable = true;
      fluxer = {
        enable = true;
        # #support in the single community.
        channels = ["1564016936159805440"];
        botRoleId = "1564022672495476737";
        adminUsers = ["1563624022032252928"];
        triageModel = "openai/gpt-6-luna";
      };
    };
    blitzcrank-mcp.enable = true;
    bramble = {
      enable = true;
      eula = true;
      address = "10.0.30.2";
      players.zekurio = "89467edf-e8e2-48be-80bf-f01a7ba50b81";
    };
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
