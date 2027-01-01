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
      lib.mkEnableOption "Pi, skills and tool defaults"
      // {
        default = true;
      };
  };

  config = lib.mkIf config.agents.enable {
    # The flake pins Pi. Sign in with ChatGPT inside Pi on each machine.
    home.sessionVariables.PI_SKIP_VERSION_CHECK = "1";
    agents.configFiles.".pi/agent/settings.json".settings = {
      defaultProvider = "openai";
      defaultModel = "gpt-6.3-astra";
      enabledModels =
        lib.concatMap (model: [
          "openai/${model}-fast"
          "openai/${model}"
        ]) [
          "gpt-6.3-astra"
          "gpt-6.2-sol"
          "gpt-6-luna"
        ];
    };

    programs.nushell.extraConfig = builtins.readFile ./pi-ssh.nu;

    programs.agent-stuff.pi.enable = true;
    # Only lilith runs Strata. Avoid probing port 8080 on the other hosts.
    home.file.".pi/agent/extensions/strata".enable = lib.mkDefault false;

    home.packages =
      [
        llmAgents.pi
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
