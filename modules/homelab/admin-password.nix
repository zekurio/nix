{
  config,
  lib,
  pkgs,
  ...
}: let
  adminGroup = "homelab-admin";
  adminUsername = config.services.homelab.adminUsername;
  adminPassword = config.sops.secrets.admin_password.path;
  consumers = [
    "prowlarr"
    "qbittorrent"
    "radarr"
    "sabnzbd"
    "sonarr"
  ];
  needsAdminPassword = lib.any (name: config.services.homelab.${name}.enable) consumers;

  provisionServarrAuth =
    pkgs.writers.writeGuileBin "servarr-provision-admin-auth" {
      libraries = [
        pkgs.guile-gcrypt
        pkgs.guile-sqlite3
      ];
    } ''
      ${builtins.readFile ./servarr_auth.scm}
      (main (command-line))
    '';

  mkServarrAuth = database: {
    postStart = lib.mkAfter ''
      ${lib.getExe provisionServarrAuth} ${lib.escapeShellArgs [database adminPassword adminUsername]}
    '';
    serviceConfig.SupplementaryGroups = [adminGroup];
  };
in {
  options.services.homelab.adminUsername = lib.mkOption {
    type = lib.types.str;
    default = "zekurio";
    description = "Admin account provisioned in each service's web UI with the shared admin password.";
  };

  config = lib.mkIf needsAdminPassword {
    users.groups.homelab-admin = {};

    sops.secrets.admin_password = {
      group = adminGroup;
      mode = "0440";
      restartUnits = map (name: "${name}.service") (lib.filter (name: config.services.homelab.${name}.enable) [
        "prowlarr"
        "radarr"
        "sabnzbd"
        "sonarr"
      ]);
    };

    systemd.services = lib.mkMerge [
      (lib.mkIf config.services.homelab.sonarr.enable {
        sonarr = mkServarrAuth "${config.services.sonarr.dataDir}/sonarr.db";
      })
      (lib.mkIf config.services.homelab.radarr.enable {
        radarr = mkServarrAuth "${config.services.radarr.dataDir}/radarr.db";
      })
      (lib.mkIf config.services.homelab.prowlarr.enable {
        prowlarr = mkServarrAuth "${config.services.prowlarr.dataDir}/prowlarr.db";
      })
    ];
  };
}
