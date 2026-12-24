{
  config,
  lib,
  ...
}: let
  cfg = config.services.homelab.blitzcrank.fluxer;
  fluxerId = lib.types.strMatching "[0-9]{17,20}";
in {
  options.services.homelab.blitzcrank.fluxer = {
    enable = lib.mkEnableOption "Blitzcrank Fluxer gateway";
    instance = lib.mkOption {
      type = lib.types.str;
      default = config.services.homelab.fluxer.origin;
      description = "Fluxer instance origin; the host reads /.well-known/fluxer from it.";
    };
    channels = lib.mkOption {
      type = lib.types.nonEmptyListOf fluxerId;
      description = "Fluxer channel IDs the bot watches.";
    };
    botRoleId = lib.mkOption {
      type = lib.types.nullOr fluxerId;
      default = null;
      description = "Fluxer role whose mentions address the bot directly.";
    };
    allowedUsers = lib.mkOption {
      type = lib.types.listOf fluxerId;
      default = [];
      description = "Fluxer user IDs allowed to ask the bot for help.";
    };
    allowedRoles = lib.mkOption {
      type = lib.types.listOf fluxerId;
      default = [];
      description = "Fluxer role IDs whose members may ask the bot for help.";
    };
    adminUsers = lib.mkOption {
      type = lib.types.listOf fluxerId;
      default = [];
      description = "Fluxer user IDs whose requests may remove or unmonitor media that plays fine. Admins need no allowed entry.";
    };
    adminRoles = lib.mkOption {
      type = lib.types.listOf fluxerId;
      default = [];
      description = "Fluxer role IDs whose members are admins, as for adminUsers.";
    };
    triageModel = lib.mkOption {
      type = lib.types.nonEmptyStr;
      example = "openai/gpt-6-luna";
      description = "Classifier as provider/model. Fluxer resolves OpenAI Luna through the Decisions API.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.homelab.blitzcrank.enable;
        message = "services.homelab.blitzcrank.fluxer requires services.homelab.blitzcrank.";
      }
      {
        assertion = lib.any (ids: ids != []) [cfg.allowedUsers cfg.allowedRoles cfg.adminUsers cfg.adminRoles];
        message = "Blitzcrank Fluxer requires at least one allowed or admin user or role.";
      }
    ];

    # FLUXER_BOT_TOKEN comes from blitzcrank_env.
    services.blitzcrank = {
      settings = {
        FLUXER_INSTANCE_URL = cfg.instance;
        FLUXER_BOT_ROLE_ID = lib.mkIf (cfg.botRoleId != null) cfg.botRoleId;
        FLUXER_CHANNELS = lib.concatStringsSep "," cfg.channels;
        FLUXER_ALLOWED_USERS = lib.concatStringsSep "," cfg.allowedUsers;
        FLUXER_ALLOWED_ROLES = lib.concatStringsSep "," cfg.allowedRoles;
        FLUXER_ADMIN_USERS = lib.concatStringsSep "," cfg.adminUsers;
        FLUXER_ADMIN_ROLES = lib.concatStringsSep "," cfg.adminRoles;
        FLUXER_TRIAGE_MODEL = cfg.triageModel;
      };
    };
  };
}
