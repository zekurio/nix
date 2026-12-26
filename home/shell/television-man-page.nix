{
  lib,
  pkgs,
  ...
}: let
  inherit (pkgs) television;
  # Where nixpkgs expects the man page.
  expected = "target/${pkgs.stdenv.hostPlatform.rust.cargoShortTarget}/assets/tv.1";
  stale = television.version != "0.15.9" || !lib.hasInfix expected television.postInstall;
in {
  # television's build.rs writes tv.1 four directories above OUT_DIR. Cargo
  # 1.100 nests OUT_DIR one level deeper, so the page misses the path that
  # nixpkgs installs it from.
  programs.television.package =
    lib.warnIf stale
    "home/shell/television-man-page.nix: nixpkgs' television is now ${television.version} (override written for 0.15.9) or installs its man page differently; delete this file if pkgs.television builds."
    (television.overrideAttrs (old: {
      preInstall =
        (old.preInstall or "")
        + ''
          if [ ! -e ${expected} ]; then
            install -Dm644 "$(find target -name tv.1 -print -quit)" ${expected}
          fi
        '';
    }));
}
