{
  services.homelab = {
    alloy.enable = true;

    blitzcrank = {
      enable = true;
      fluxer = {
        enable = true;
        # #support in the single community.
        channels = ["1564016936159805440"];
        adminUsers = ["1563624022032252928"];
        triageModel = "openai/gpt-6-luna";
      };
    };
    blitzcrank-mcp.enable = true;
    bridgerr.enable = true;
    configarr.enable = true;
    coolercontrol.enable = true;
    immich.enable = true;
    invidious.enable = true;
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
  };
}
