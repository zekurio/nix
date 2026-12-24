# Covers what `nix flake check` skips and tests the helper scripts.
{
  self,
  pkgs,
}: let
  inherit (pkgs) lib;

  # The check ignores darwinConfigurations and only confirms that a NixOS
  # toplevel is a derivation, which misses warnings and errors in lazy
  # options such as boot.extraModulePackages. Computing the derivation path
  # evaluates each host in full without building it.
  evaluate = name: toplevel:
    pkgs.writeText "${name}-drv-path" (builtins.unsafeDiscardStringContext toplevel.drvPath);
  hosts =
    lib.mapAttrs (name: host: evaluate name host.config.system.build.toplevel) self.nixosConfigurations
    // lib.mapAttrs (name: host: evaluate name host.system) self.darwinConfigurations;

  # Each script has a test_<name>.scm beside it.
  guileScripts = {
    merge_json = ./home/agents;
    servarr_auth = ./modules/homelab/servarr;
    hdr_mode = ./hosts/lilith/desktop/hdr;
    evo75_light = ./hosts/lilith/desktop/overnight;
  };
  guileEnv = pkgs.buildEnv {
    name = "guile-check-env";
    paths = [
      pkgs.guile
      pkgs.guile-gcrypt
      pkgs.guile-json
      pkgs.guile-sqlite3
    ];
  };
in
  # One platform is enough to evaluate every host.
  lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux hosts
  // {
    guile-scripts = pkgs.runCommand "guile-scripts-test" {nativeBuildInputs = [guileEnv];} ''
      export HOME=$(mktemp -d)
      export TMPDIR="$HOME"
      export GUILE_AUTO_COMPILE=0
      # Keep GUILE_LOAD_COMPILED_PATH unset during compile checks so
      # -Warity-mismatch reads module sources cleanly.
      export GUILE_LOAD_PATH="${guileEnv}/${pkgs.guile.siteDir}"

      check() {
        local dir=$1 name=$2 script
        for script in "$name" "test_$name"; do
          guild compile -W3 -L "$dir" -o "$HOME/$script.go" "$dir/$script.scm" 2>"$HOME/$script.err"
          if [ -s "$HOME/$script.err" ]; then
            cat "$HOME/$script.err" >&2
            exit 1
          fi
        done
        guile --no-auto-compile -L "$dir" -s "$dir/test_$name.scm"
      }

      ${lib.concatStrings (lib.mapAttrsToList (name: dir: "check ${dir} ${name}\n") guileScripts)}
      touch $out
    '';

    media-cleanup =
      pkgs.runCommand "media-cleanup-test" {
        nativeBuildInputs = [
          (pkgs.python3.withPackages (ps: [ps.pycountry]))
          pkgs.ffmpeg-headless
          pkgs.mkvtoolnix-cli
          pkgs.coreutils
        ];
      } ''
        export PYTHONDONTWRITEBYTECODE=1
        python3 ${./modules/homelab/media-cleanup}/test-clean-import.py
        touch $out
      '';
  }
