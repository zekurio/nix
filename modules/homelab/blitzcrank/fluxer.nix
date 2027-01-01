{
  config,
  lib,
  ...
}: {
  config = lib.mkIf config.services.homelab.blitzcrank.enable {
    # FLUXER_BOT_TOKEN comes from blitzcrank_env.
    services.blitzcrank.settings = {
      FLUXER_INSTANCE_URL = config.services.homelab.fluxer.origin;
      FLUXER_CHANNELS = "1564016936159805440"; # #support
      FLUXER_BOT_ROLE_ID = "1564022672495476737";
      FLUXER_TRIAGE_MODEL = "openai/gpt-6-luna";

      # Only the named admin can ask the bot for help.
      FLUXER_ADMIN_USERS = "1563624022032252928";
      FLUXER_ADMIN_ROLES = "";
      FLUXER_ALLOWED_USERS = "";
      FLUXER_ALLOWED_ROLES = "";
    };
  };
}
