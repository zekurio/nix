{pkgs, ...}: let
  knownHosts = pkgs.writeText "adam-known-hosts" ''
    [10.0.30.2]:2200 ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICpr7WhRzQOSodbOLrJRuEkLECHsMsuNLMFpiRM8/Uul
  '';
in {
  # Initiate the connection from the LAN so the DMZ cannot open connections
  # to the desktop. Keep the forwarding key independent of the desktop agent.
  systemd.services.t3code-tunnel = {
    description = "Forward Lilith's T3 desktop server to Adam";
    wantedBy = ["multi-user.target"];
    after = ["network.target"];
    serviceConfig = {
      DynamicUser = true;
      LoadCredential = "key:/var/lib/t3code-tunnel/id_ed25519";
      ExecStart = builtins.concatStringsSep " " [
        "${pkgs.openssh}/bin/ssh -F none -NT -p 2200 -i %d/key"
        "-o BatchMode=yes -o IdentitiesOnly=yes -o ExitOnForwardFailure=yes"
        "-o StrictHostKeyChecking=yes -o UserKnownHostsFile=${knownHosts}"
        "-o ConnectTimeout=10 -o ServerAliveInterval=15 -o ServerAliveCountMax=2"
        "-R 127.0.0.1:13774:127.0.0.1:3773 t3-tunnel@10.0.30.2"
      ];
      Restart = "always";
      RestartSec = 5;
    };
  };
}
