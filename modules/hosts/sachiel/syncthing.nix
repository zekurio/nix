{
  home-manager.users.zekurio = {
    config,
    lib,
    ...
  }: {
    # Home Manager's syncthing-init uses PUT on /rest/config/options, which
    # resets unspecified options, so leave settings empty while GUI-paired.
    services.syncthing = {
      enable = true;
      overrideDevices = false;
      overrideFolders = false;
    };

    home.packages = [config.services.syncthing.package];

    home.activation.syncthingPictureDirs = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run mkdir -p \
        ${lib.escapeShellArg "${config.home.homeDirectory}/Pictures/Wallpapers"} \
        ${lib.escapeShellArg "${config.home.homeDirectory}/Pictures/Avatars"}
    '';
  };
}
