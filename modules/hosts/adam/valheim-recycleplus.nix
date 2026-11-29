{pkgs, ...}: let
  # RecyclePlus syncs its server settings to clients, so players must install
  # this same version.
  recyclePlus = pkgs.fetchzip {
    name = "recycle-plus-1.3.9";
    url = "https://thunderstore.io/package/download/TastyChickenLegs/RecyclePlus/1.3.9/";
    extension = "zip";
    stripRoot = false;
    hash = "sha256-fQFwXsC/t1gx6grj0csVa1cPg0fKFm46goPd180T2ss=";
  };
in {
  services.homelab.valheim.pluginFiles."RecyclePlus.dll" = "${recyclePlus}/RecyclePlus.dll";
}
