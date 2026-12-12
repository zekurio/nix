{
  inputs,
  pkgs,
  ...
}: {
  environment.systemPackages = [inputs.sonora.packages.${pkgs.stdenv.hostPlatform.system}.default];
}
