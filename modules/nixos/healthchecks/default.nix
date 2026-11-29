{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.healthchecks;
  host = config.networking.hostName;
  heartbeatCheck = "${host}-heartbeat";
  heartbeatSchedule = "*:0/5";

  hc = pkgs.writers.writeBabashkaBin "hc" {
    makeWrapperArgs = [
      "--prefix"
      "PATH"
      ":"
      (lib.makeBinPath [config.systemd.package])
    ];
  } (builtins.readFile ./hc.bb);

  # A check created by its first ping expects one ping a day, whatever the
  # timer behind it. healthchecks.io parses OnCalendar itself, so each check
  # gets its timer's own schedule instead.
  checks =
    {
      ${heartbeatCheck} = {
        schedule = heartbeatSchedule;
        grace = 15 * 60;
      };
    }
    // lib.mapAttrs' (_: unit: lib.nameValuePair unit.slug {inherit (unit) schedule grace;}) cfg.units;

  # Matching on the slug updates the check the pings already created. "*"
  # attaches every integration, as a check created by a ping gets.
  checksFile = pkgs.writeText "healthchecks-checks.json" (builtins.toJSON (
    lib.mapAttrsToList (slug: check:
      check
      // {
        name = slug;
        inherit slug;
        tz = config.time.timeZone;
        channels = "*";
        unique = ["slug"];
      })
    checks
  ));
in {
  options.modules.healthchecks = {
    enable = lib.mkEnableOption "healthchecks.io pings for uptime and auto-upgrades";
    pingKeyFile = lib.mkOption {
      type = lib.types.path;
      description = ''
        File holding the healthchecks.io project's ping key. Anyone with it
        can ping the project's checks and so hide an outage; keep it secret.
      '';
    };
    apiKeyFile = lib.mkOption {
      type = lib.types.path;
      description = ''
        File holding a read-write API key for the same project, used to set
        each check's schedule. It can edit and delete every check in the
        project; keep it secret.
      '';
    };

    units = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule ({name, ...}: {
        options = {
          slug = lib.mkOption {
            type = lib.types.str;
            default = "${host}-${name}";
            description = "Slug of the service's check.";
          };
          schedule = lib.mkOption {
            type = lib.types.str;
            description = "When the service runs, as a systemd calendar expression.";
          };
          grace = lib.mkOption {
            type = lib.types.ints.positive;
            description = ''
              Seconds past the schedule before a missing ping alerts. A run
              also pings at its start, so this is the longest it may take.
            '';
          };
        };
      }));
      default = {};
      description = ''
        Services, by unit name, that ping a check of their own at the start
        and end of each run. The check alerts when a run fails, hangs past
        its grace, or never starts, which onFailure cannot see.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services = lib.mkMerge [
      {
        # healthchecks.io alerts once these pings stop. That covers the host
        # being down or offline, which nothing on the host can report.
        healthchecks-heartbeat = {
          description = "Ping healthchecks.io while this host is up";
          startAt = heartbeatSchedule;
          serviceConfig = {
            Type = "oneshot";
            # A missed ping is what the check is there to notice, so a failed
            # one does not also leave the unit failed.
            ExecStart = "-${lib.getExe hc} ping ${cfg.pingKeyFile} ${heartbeatCheck}";
          };
        };

        # The check definitions are part of the unit, so a switch that changes
        # them runs it again. Unlike a ping, a failure here leaves the unit
        # failed: a wrong schedule means false alerts or missed ones.
        healthchecks-provision = {
          description = "Set this host's healthchecks.io check schedules";
          wantedBy = ["multi-user.target"];
          wants = ["network-online.target"];
          after = ["network-online.target"];
          inherit (config.modules.notify) onFailure;
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${lib.getExe hc} provision ${cfg.apiKeyFile} ${checksFile}";
          };
        };
      }

      # The start ping lets healthchecks.io also flag a run that hangs. The
      # result ping runs last: a failing ExecStopPost before it skips the
      # rest, so a run whose cleanup fails never reports success.
      (lib.mapAttrs (_: unit: {
          serviceConfig = {
            ExecStartPre = lib.mkBefore ["-${lib.getExe hc} ping ${cfg.pingKeyFile} ${unit.slug} start"];
            ExecStopPost = lib.mkAfter ["-${lib.getExe hc} result ${cfg.pingKeyFile} ${unit.slug}"];
          };
        })
        cfg.units)
    ];

    modules.healthchecks.units.nixos-upgrade = lib.mkIf config.system.autoUpgrade.enable {
      slug = "${host}-upgrade";
      schedule = config.system.autoUpgrade.dates;
      # Also covers the timer's randomized delay and a build that misses
      # the caches.
      grace = 3 * 60 * 60;
    };
  };
}
