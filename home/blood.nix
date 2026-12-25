{
  config,
  inputs,
  lib,
  ...
}: let
  inherit (config.programs.blood.package) skill;
in {
  imports = [inputs.blood-nix.homeManagerModules.default];

  programs.blood.enable = true;

  # blood-nix's skill.targets writes to .codex/skills and
  # .gemini/antigravity/skills; link to the directories our agents read.
  home.file = lib.mkIf config.agents.enable {
    ".agents/skills/blood".source = skill;
    ".claude/skills/blood".source = skill;
    ".gemini/config/skills/blood".source = skill;
  };
}
