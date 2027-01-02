{
  config,
  lib,
  ...
}: {
  config = lib.mkIf config.agents.enable {
    home.file.".pi/agent/subagents.json".text = builtins.toJSON {
      maxConcurrency = 3;
      maxTurns = 12;
      timeoutMs = 180000;
      maxReportChars = 6000;
      defaults = {
        model = "inherit";
        thinking = "inherit";
      };
      tools = ["read" "grep" "find" "ls" "web_search" "web_extract"];
    };
  };
}
