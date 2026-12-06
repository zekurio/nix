{pkgs, ...}: {
  home.packages = with pkgs; [
    age
    devenv
    duf
    dust
    envsubst
    gh
    nil
    nixd
    nodejs
    sops
  ];
}
