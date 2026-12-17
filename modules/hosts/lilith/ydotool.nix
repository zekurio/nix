{
  config,
  lib,
  ...
}: {
  config = lib.mkIf config.home-manager.users.zekurio.agents.computerUse.enable {
    programs.ydotool.enable = true;
    users.users.zekurio.extraGroups = [config.programs.ydotool.group];
  };
}
