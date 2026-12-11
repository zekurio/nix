{
  services.homelab = {
    alloy.enable = true;
    alloy-next.enable = true;
    anvil.enable = true;

    aurral.enable = true;
    blitzcrank = {
      enable = true;
      fluxer = {
        enable = true;
        # #support in the single community.
        channels = ["1564016936159805440"];
        adminUsers = ["1563624022032252928"];
        triageModel = "opencode/jev-1.13";
      };
    };
    blitzcrank-mcp.enable = true;
    configarr.enable = true;
    coolercontrol.enable = true;
    fluxer.enable = true;
    immich.enable = true;
    mediaShare.enable = true;
    orianna.enable = true;
    papra.enable = true;
    pocket-id.enable = true;
    prowlarr.enable = true;
    radarr.enable = true;
    sabnzbd.enable = true;
    silo.enable = true;
    slskd.enable = true;
    sonarr.enable = true;
    syncthing.enable = true;
    t3code.enable = true;
  };
}
