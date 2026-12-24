{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.valheim;
  dataDir = "/var/lib/valheim";
  vplusDir = "${dataDir}/config/valheimplus";
  pluginsDir = "${vplusDir}/plugins";
  # Vanilla has no stamina modifier. V+ treats -100 as zero cost and applies
  # the movement values when a player spawns. The image merges VPCFG values
  # into the persisted config and never removes keys, so builders mode
  # toggles the sections instead of dropping them.
  noStamina = {
    VPCFG_Stamina_enabled = lib.boolToString cfg.buildersMode;
    VPCFG_Stamina_dodgeStaminaUsage = "-100";
    VPCFG_Stamina_encumberedStaminaDrain = "-100";
    VPCFG_Stamina_jumpStaminaDrain = "-100";
    VPCFG_Stamina_runStaminaDrain = "-100";
    VPCFG_Stamina_sneakStaminaDrain = "-100";
    VPCFG_Stamina_swimStaminaDrain = "-100";

    VPCFG_StaminaUsage_enabled = lib.boolToString cfg.buildersMode;
    VPCFG_StaminaUsage_axes = "-100";
    VPCFG_StaminaUsage_blocking = "-100";
    VPCFG_StaminaUsage_bows = "-100";
    VPCFG_StaminaUsage_clubs = "-100";
    VPCFG_StaminaUsage_knives = "-100";
    VPCFG_StaminaUsage_pickaxes = "-100";
    VPCFG_StaminaUsage_polearms = "-100";
    VPCFG_StaminaUsage_spears = "-100";
    VPCFG_StaminaUsage_swords = "-100";
    VPCFG_StaminaUsage_unarmed = "-100";
    VPCFG_StaminaUsage_hammer = "-100";
    VPCFG_StaminaUsage_hoe = "-100";
    VPCFG_StaminaUsage_cultivator = "-100";
    VPCFG_StaminaUsage_fishing = "-100";
  };

  syncPlugins = pkgs.writeShellApplication {
    name = "valheim-sync-plugins";
    runtimeInputs = [pkgs.coreutils];
    text = ''
      # Rebuild the plugin directory from scratch so removed mods do not linger
      # in the persistent volume the container copies from at startup.
      rm -rf ${lib.escapeShellArg pluginsDir}
      install -d -o 1000 -g 1000 -m 0755 ${lib.escapeShellArg pluginsDir}
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (rel: src: ''
          install -D -o 1000 -g 1000 -m 0644 ${lib.escapeShellArg src} ${lib.escapeShellArg "${pluginsDir}/${rel}"}
        '')
        cfg.pluginFiles
      )}
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (rel: src: ''
          cp -rT --no-preserve=mode,ownership ${lib.escapeShellArg src} ${lib.escapeShellArg "${pluginsDir}/${rel}"}
          chown -R 1000:1000 ${lib.escapeShellArg "${pluginsDir}/${rel}"}
        '')
        cfg.pluginDirs
      )}
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (rel: src: ''
          install -D -o 1000 -g 1000 -m 0644 ${lib.escapeShellArg src} ${lib.escapeShellArg "${vplusDir}/${rel}"}
        '')
        cfg.configFiles
      )}
    '';
  };
in {
  options.services.homelab.valheim = {
    enable = lib.mkEnableOption "Valheim dedicated server with Valheim Plus";

    image = lib.mkOption {
      type = lib.types.str;
      default = "ghcr.io/community-valheim-tools/valheim-server:latest";
      description = "Container image to run.";
    };

    serverName = lib.mkOption {
      type = lib.types.str;
      default = "zekurio's Valheim server";
      description = "Display name shown to players.";
    };

    worldName = lib.mkOption {
      type = lib.types.str;
      default = "Midgard";
      description = "Persistent world name. Changing this selects a different world.";
    };

    public = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to list the server in the community server browser.";
    };

    buildersMode = lib.mkEnableOption "free building, passive enemies, and no stamina use";

    modifiers = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      example = {combat = "easy";};
      description = "World modifiers applied on top of the preset, as passed to `-modifier`.";
    };

    extraEnvironment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      example = {VPCFG_Player_baseMaximumWeight = "450";};
      description = "Additional non-secret container settings, including VPCFG overrides.";
    };

    pluginFiles = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
      description = "Plugin files installed relative to valheimplus/plugins/ before container start.";
    };

    pluginDirs = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
      description = "Plugin directories copied relative to valheimplus/plugins/ before container start.";
    };

    configFiles = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
      description = "Mod configuration files installed relative to valheimplus/ before container start.";
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.podman = {
      enable = true;
      dockerSocket.enable = true;
      autoPrune = {
        enable = true;
        dates = "daily";
      };
    };
    virtualisation.oci-containers.backend = "podman";
    systemd.network.networks."99-podman" = {
      matchConfig.Name = "podman0 veth*";
      networkConfig.DHCP = "no";
      linkConfig.Unmanaged = true;
    };
    users.users.zekurio.extraGroups = ["podman"];
    environment.systemPackages = [pkgs.podman-compose];

    virtualisation.oci-containers.containers.valheim = {
      image = cfg.image;
      autoStart = true;
      extraOptions = ["--stop-timeout=120"];
      environment =
        {
          PUID = "1000";
          PGID = "1000";
          TZ = config.time.timeZone;
          SERVER_NAME = cfg.serverName;
          WORLD_NAME = cfg.worldName;
          SERVER_PUBLIC = lib.boolToString cfg.public;
          SERVER_PORT = "2456";
          CROSSPLAY = "false";
          # Hammer gives free building and passive enemies. Presets persist in
          # the world, so leaving builders mode must pass normal explicitly.
          # The server applies arguments in order, so modifiers follow the
          # preset, and the preset resets any modifier dropped from config.
          SERVER_ARGS = lib.concatStringsSep " " (
            [
              "-preset ${
                if cfg.buildersMode
                then "hammer"
                else "normal"
              }"
            ]
            ++ lib.mapAttrsToList (name: value: "-modifier ${name} ${value}") cfg.modifiers
          );
          VALHEIM_PLUS = "true";
          VALHEIM_PLUS_REPO = "Grantapher/ValheimPlus";
          VPCFG_Server_enabled = "true";
          VPCFG_Server_enforceMod = "true";
          VPCFG_Server_serverSyncsConfig = "true";
          UPDATE_CRON = "0 6 * * *";
          UPDATE_IF_IDLE = "true";
          # Guard against a save corrupting the world; skip backups while idle.
          BACKUPS = "true";
          BACKUPS_CRON = "5 */6 * * *";
          BACKUPS_IF_IDLE = "false";
          BACKUPS_MAX_AGE = "7";
        }
        // noStamina
        // cfg.extraEnvironment;
      environmentFiles = [config.sops.templates."valheim.env".path];
      # Some mod RPCs use game port + 2 in addition to the game/query ports.
      ports = ["2456-2458:2456-2458/udp"];
      volumes = [
        "${dataDir}/config:/config"
        "${dataDir}/data:/opt/valheim"
      ];
    };

    systemd.tmpfiles.rules = [
      "d ${dataDir} 0750 1000 1000 -"
      "d ${dataDir}/config 0750 1000 1000 -"
      "d ${dataDir}/data 0750 1000 1000 -"
    ];
    # Allow the container's two-minute world-save grace period to finish.
    systemd.services.podman-valheim.serviceConfig = {
      TimeoutStopSec = lib.mkForce 150;
      ExecStartPre = lib.mkBefore [(lib.getExe syncPlugins)];
    };

    # Valheim uses UDP directly, so it does not have an HTTP Caddy vhost.
    networking.firewall.allowedUDPPorts = [2456 2457 2458];

    sops.secrets.valheim_password = {};
    sops.templates."valheim.env" = {
      content = ''
        SERVER_PASS=${config.sops.placeholder.valheim_password}
      '';
      restartUnits = ["podman-valheim.service"];
    };
  };
}
