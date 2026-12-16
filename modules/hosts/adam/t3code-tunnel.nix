{lib, ...}: {
  users.groups.t3-tunnel = {};
  users.users.t3-tunnel = {
    isSystemUser = true;
    group = "t3-tunnel";
    openssh.authorizedKeys.keys = [
      ''from="10.0.0.3",restrict,port-forwarding,permitlisten="127.0.0.1:13774" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEP5eLGLuxQY+ZOMyeNBOqSoEA/LQcD7bmOQmB8uXcFW lilith-t3''
    ];
  };

  # permitlisten restricts reverse forwards only. Block shell sessions,
  # outbound forwards and Unix sockets for this account as well.
  services.openssh.extraConfig = lib.mkAfter ''
    Match User t3-tunnel
      MaxSessions 0
      AllowTcpForwarding remote
      AllowStreamLocalForwarding no
      ClientAliveInterval 15
      ClientAliveCountMax 2
    Match all
  '';
}
