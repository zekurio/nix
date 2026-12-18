{pkgs, ...}: {
  environment = {
    systemPackages = [
      pkgs.jq
      pkgs.kitty.terminfo
    ];
    sessionVariables.COLORTERM = "truecolor";
  };
}
