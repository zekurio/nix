{
  config,
  lib,
  ...
}: let
  units = config.services.homelab.adminPasswordUnits;
in {
  options.services.homelab = {
    adminUsername = lib.mkOption {
      type = lib.types.str;
      default = "zekurio";
      description = "Admin account provisioned in each service's web UI with the shared admin password.";
    };
    adminPasswordUnits = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = ''
        Units that provision their login from the admin_password secret. The
        secret only exists while this list has entries, and changing it
        restarts them.
      '';
    };
  };

  config = lib.mkIf (units != []) {
    users.groups.homelab-admin = {};
    sops.secrets.admin_password = {
      group = "homelab-admin";
      mode = "0440";
      restartUnits = units;
    };
  };
}
