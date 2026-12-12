{
  home-manager.users.zekurio.launchd.agents.t3code-tunnel = {
    enable = true;
    config = {
      Label = "me.zekurio.t3code-tunnel";
      ProgramArguments = [
        "/usr/bin/ssh"
        "-NT"
        # A shared SSH master would outlive the agent and retain the port.
        "-S"
        "none"
        "-o"
        "ControlMaster=no"
        "-o"
        "BatchMode=yes"
        "-o"
        "StrictHostKeyChecking=yes"
        "-o"
        "ExitOnForwardFailure=yes"
        "-o"
        "ConnectTimeout=10"
        "-o"
        "ServerAliveInterval=15"
        "-o"
        "ServerAliveCountMax=2"
        "-R"
        "127.0.0.1:13773:127.0.0.1:3773"
        "adam"
      ];
      KeepAlive = true;
      ThrottleInterval = 30;
      ProcessType = "Background";
    };
  };
}
