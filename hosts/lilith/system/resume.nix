# Units that repair what a sleep cycle breaks.
{
  config,
  lib,
  ...
}: let
  cfg = config.modules.resume;
  user = config.users.users.zekurio;
  runtimeDir = "/run/user/${toString user.uid}";
  sleepTargets = [
    "suspend.target"
    "hibernate.target"
    "hybrid-sleep.target"
    "suspend-then-hibernate.target"
  ];
in {
  options.modules.resume = {
    services = lib.mkOption {
      type = with lib.types; attrsOf (attrsOf anything);
      default = {};
      description = "systemd services to run once after every resume, as <name>-resume.service.";
    };
    userUnits = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          description = lib.mkOption {type = lib.types.str;};
          systemctl = lib.mkOption {
            type = lib.types.str;
            example = "try-restart wireplumber.service";
            description = "Arguments for `systemctl --user` in the desktop session.";
          };
        };
      });
      default = {};
      description = "User units to start or restart after every resume, if a session is running.";
    };
  };

  config = {
    systemd.services =
      lib.mapAttrs' (name: service:
        lib.nameValuePair "${name}-resume" (lib.mkMerge [
          service
          {
            wantedBy = sleepTargets;
            after = sleepTargets;
            serviceConfig.Type = "oneshot";
          }
        ]))
      cfg.services;

    modules.resume.services =
      lib.mapAttrs (_: unit: {
        inherit (unit) description;
        unitConfig.ConditionPathExists = "${runtimeDir}/bus";
        environment.XDG_RUNTIME_DIR = runtimeDir;
        serviceConfig = {
          User = user.name;
          ExecStart = "${config.systemd.package}/bin/systemctl --user ${unit.systemctl}";
        };
      })
      cfg.userUnits;
  };
}
