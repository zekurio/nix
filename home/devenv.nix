{
  lib,
  pkgs,
  ...
}: let
  # nixpkgs builds nixComponents_git with libgit2 2.0, but devenv reuses that
  # scope for its own Nix 2.35, which only compiles against 1.9.
  # https://github.com/NixOS/nixpkgs/pull/606791 gates the bump by version.
  fixed = pkgs.devenv.override {
    nixVersions =
      pkgs.nixVersions
      // {
        nixComponents_git = pkgs.nixVersions.nixComponents_git.overrideScope (_: _: {
          inherit (pkgs) libgit2;
        });
      };
  };
  # Equal derivations mean nixpkgs already picks the right libgit2.
  stale = pkgs.devenv.version != "2.4.0" || pkgs.devenv.drvPath == fixed.drvPath;
in {
  home.packages = [
    (lib.warnIf stale
      "home/devenv.nix: nixpkgs' devenv is now ${pkgs.devenv.version} (override written for 2.4.0) or no longer needs the libgit2 override; delete this file and add devenv back to home/default.nix."
      fixed)
  ];
}
