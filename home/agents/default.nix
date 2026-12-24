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
      lib.mkEnableOption "coding agent CLIs, T3 Code, skills and tool defaults"
      // {
        default = true;
      };

    desktop = lib.mkEnableOption "the T3 Code desktop app";

    packages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      description = "The agent CLIs and the tools they use, for the user's PATH and T3 Code's.";
    };
  };

  config = lib.mkIf config.agents.enable {
    agents.packages =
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

    home.packages = config.agents.packages;
  };
}
