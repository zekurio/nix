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

  home.file.".agents/skills/blood".source = lib.mkIf config.agents.enable skill;
}
