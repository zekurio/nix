{pkgs, ...}: let
  thunderstore = {
    name,
    path,
    hash,
  }:
    pkgs.fetchzip {
      inherit name hash;
      url = "https://thunderstore.io/package/download/${path}/";
      extension = "zip";
      stripRoot = false;
    };

  # Jötunn rejects clients whose Jötunn differs by any version part, so this
  # tracks the latest release that mod managers install.
  jotunn = pkgs.fetchurl {
    url = "https://github.com/Valheim-Modding/Jotunn/releases/download/v2.30.2/Jotunn.dll";
    hash = "sha256-aJFuwSWoe8Gb1X4NiQQRYW0VUYrF6AnxDRSp4COJC2A=";
  };
  planBuild = thunderstore {
    name = "planbuild-0.20.0";
    path = "MathiasDecrock/PlanBuild/0.20.0";
    hash = "sha256-mazTb+pA0jV/ejTOZONv1LkUUSnoJFGiDYFOdU9uLrk=";
  };
  # RecyclePlus syncs its server settings to clients, so players must install
  # this same version.
  recyclePlus = thunderstore {
    name = "recycle-plus-1.3.9";
    path = "TastyChickenLegs/RecyclePlus/1.3.9";
    hash = "sha256-fQFwXsC/t1gx6grj0csVa1cPg0fKFm46goPd180T2ss=";
  };
  valheimTune = pkgs.fetchurl {
    url = "https://github.com/Akoozie/ValheimTune/releases/download/v0.7.9/ValheimTune.dll";
    hash = "sha256-jgDHFHaAarjtbjRKpjnLCNXZ606Q06fHfk3i8LZ8W5o=";
  };
in {
  services.homelab.valheim = {
    pluginFiles = {
      "Jotunn/Jotunn.dll" = jotunn;
      "RecyclePlus.dll" = "${recyclePlus}/RecyclePlus.dll";
      "ValheimTune.dll" = valheimTune;
    };
    pluginDirs."PlanBuild" = "${planBuild}/plugins/PlanBuild";

    configFiles = {
      # The relative default search path scans the whole server install. Keep
      # uploaded blueprints in the persistent config volume instead.
      "marcopogo.PlanBuild.cfg" = pkgs.writeText "marcopogo.PlanBuild.cfg" ''
        [Server Settings]
        Allow direct build = true
        Allow terrain tools = true
        Allow serverside blueprints = true

        [Directories]
        Search directory = /config/valheimplus/PlanBuild/blueprints
        Save directory = /config/valheimplus/PlanBuild/blueprints
      '';

      # Only tune delivery capacity and frame cadence. Keep the plugin's
      # optional object selection, save changes and cleanup disabled.
      "akoozie.valheimtune.cfg" = pkgs.writeText "akoozie.valheimtune.cfg" ''
        [Measure]
        LogIntervalSeconds = 30
        ConfigReloadSeconds = 5

        [Server]
        TargetFrameRate = 60
        DeferAssetUnload = false
        SkipRenderMesh = false

        [Sync]
        OverrideSendWindow = true
        SendWindowBytes = 32768
        MinHeadroomBytes = 4096
        AllPeersPerRound = false
        DirtySets = false
        TopKSort = false
        RelayMinIntervalMs = 0

        [Steam]
        OverrideSendRate = true
        SendRateMinBytesPerSec = 153600
        SendRateMaxBytesPerSec = 524288

        [Receive]
        MaxPacketsPerPeerPerFrame = 0

        [Fixes]
        SaveDirtyFix = false
        SpawnerLinkFix = false
        DeadZdoPrune = false
        DisconnectNoSleep = false
        GlobalKeyDedupe = false

        [Cleanup]
        FloatingDropsRun = false
        FloatingDropsDelete = false

        [Compat]
        DisableOnUnknownBuild = true
      '';
    };
  };
}
