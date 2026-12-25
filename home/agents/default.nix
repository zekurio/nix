{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in {
  options.agents = {
    enable =
      lib.mkEnableOption "coding agent CLIs, skills and tool defaults"
      // {
        default = true;
      };
  };

  config = lib.mkIf config.agents.enable {
    home.packages =
      [
        llmAgents.antigravity-cli
        llmAgents.claude-code
        llmAgents.codex
        llmAgents.opencode2
      ]
      # Tools agents reach for first; without them they fail and retry via
      # `nix run`.
      ++ [
        pkgs.fd
        pkgs.file
        pkgs.imagemagick
        pkgs.jq
        pkgs.python3
        pkgs.ripgrep
        pkgs.sqlite
        pkgs.unzip
        pkgs.yq-go
      ]
      ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.bubblewrap;
  };
}
