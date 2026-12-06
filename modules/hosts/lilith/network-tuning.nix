{
  # BBR paces by measured bandwidth instead of backing off on packet loss,
  # paired with fq for pacing. default_qdisc applies only to interfaces
  # brought up after it is set, so running ones switch on the next reboot.
  boot.kernelModules = ["tcp_bbr"];
  boot.kernel.sysctl = {
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
  };
}
