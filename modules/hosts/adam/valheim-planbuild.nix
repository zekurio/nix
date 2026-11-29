{pkgs, ...}: let
  # Jötunn rejects clients whose Jötunn differs by any version part, so this
  # tracks the latest release that mod managers install.
  jotunn = pkgs.fetchurl {
    url = "https://github.com/Valheim-Modding/Jotunn/releases/download/v2.30.2/Jotunn.dll";
    hash = "sha256-aJFuwSWoe8Gb1X4NiQQRYW0VUYrF6AnxDRSp4COJC2A=";
  };
  planBuild = pkgs.fetchzip {
    name = "planbuild-0.20.0";
    url = "https://thunderstore.io/package/download/MathiasDecrock/PlanBuild/0.20.0/";
    extension = "zip";
    stripRoot = false;
    hash = "sha256-mazTb+pA0jV/ejTOZONv1LkUUSnoJFGiDYFOdU9uLrk=";
  };
  # The relative default search path scans the whole server install. Keep
  # uploaded blueprints in the persistent config volume instead.
  settings = pkgs.writeText "marcopogo.PlanBuild.cfg" ''
    [Server Settings]
    Allow direct build = true
    Allow terrain tools = true
    Allow serverside blueprints = true

    [Directories]
    Search directory = /config/valheimplus/PlanBuild/blueprints
    Save directory = /config/valheimplus/PlanBuild/blueprints
  '';
in {
  services.homelab.valheim = {
    pluginFiles."Jotunn/Jotunn.dll" = jotunn;
    pluginDirs."PlanBuild" = "${planBuild}/plugins/PlanBuild";
    configFiles."marcopogo.PlanBuild.cfg" = settings;
  };
}
