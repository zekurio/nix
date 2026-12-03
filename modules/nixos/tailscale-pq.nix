{
  config,
  lib,
  pkgs,
  ...
}: let
  # Tailscale 1.106.3 adds ML-KEM-768 (Noise IKhfs) post-quantum hybrid
  # WireGuard handshakes between supported peers. Override nixpkgs' 1.104.7
  # until nixpkgs-unstable catches up.
  tailscale =
    lib.warnIf (lib.versionAtLeast pkgs.tailscale.version "1.106.3")
    "modules/nixos/tailscale-pq.nix: nixpkgs ships Tailscale ${pkgs.tailscale.version} (>= 1.106.3). Delete this file."
    (pkgs.tailscale.overrideAttrs (finalAttrs: _: {
      version = "1.106.3";
      src = pkgs.fetchFromGitHub {
        owner = "tailscale";
        repo = "tailscale";
        tag = "v${finalAttrs.version}";
        hash = "sha256-xdNOzdp+ZI4y2zL4nYnvccFxq/cchQ+S3AG3Qwyf2/w=";
      };
      patches = [];
      vendorHash = "sha256-OtxkMh/cpH2wN0+yThIRCVgtTwzK7rCqDl0LDgrVEYg=";
    }));
in {
  config = lib.mkIf config.services.tailscale.enable {
    services.tailscale.package = tailscale;
  };
}
