{
  networking = {
    useDHCP = false;
    useNetworkd = true;
  };

  services.resolved.enable = true;

  # BBR paces by measured bandwidth instead of backing off at every loss,
  # which keeps remote clients on lossy paths fast. It needs fq for pacing.
  # QUIC (HTTP/3) runs its own congestion control in Caddy and is unaffected.
  #
  # default_qdisc applies only to interfaces brought up after it is set, so
  # a switch leaves the running ones on fq_codel until the next reboot.
  boot.kernelModules = ["tcp_bbr"];
  boot.kernel.sysctl = {
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
  };
}
