{
  inputs,
  pkgs,
  ...
}: {
  environment.systemPackages = [inputs.lumen.packages.${pkgs.stdenv.hostPlatform.system}.default];
}
