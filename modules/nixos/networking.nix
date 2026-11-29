{lib, ...}: {
  networking = {
    useDHCP = lib.mkDefault false;
    useNetworkd = lib.mkDefault true;
  };

  services.resolved.enable = lib.mkDefault true;
}
