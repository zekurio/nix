{
  description = "Nix configurations for my NixOS hosts and macOS";

  # Parsed statically, so it has to stay a literal. modules/common/nix.nix
  # reads these caches back for the daemon of every host.
  nixConfig = {
    extra-substituters = [
      "https://cache.numtide.com"
      "https://cachix.cachix.org"
      "https://nixpkgs.cachix.org"
      "https://nix-community.cachix.org"
      "https://nyx-cache.chaotic.cx/"
      "https://zekurio.cachix.org"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "cachix.cachix.org-1:eWNHQldwUO7G2VkjpnjDbWwy4KQ/HNxht7H4SSoMckM="
      "nixpkgs.cachix.org-1:q91R6hxbwFvDqTSDKwDAV4T5PxqXGxswD8vhONFMeOE="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "nyx-cache.chaotic.cx:dJxTrgMC3V3cFfyIiBQDQorG6k1LsqurH/srpMSq7qk="
      "zekurio.cachix.org-1:mv0mACvSLZtBkXXh5YDPPXmFBJ/eO+VkSzep6LJZrAg="
    ];
    download-buffer-size = 268435456;
  };

  inputs = {
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    import-tree.url = "github:vic/import-tree";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # Antigravity, Claude Code, Codex, opencode and T3 Code. Keep its own
    # nixpkgs pin: cache.numtide.com only serves builds made against that pin.
    llm-agents.url = "github:numtide/llm-agents.nix";
    # Shared agent skills.
    agent-stuff = {
      url = "github:zekurio/agent-stuff";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    helium = {
      url = "github:schembriaiden/helium-browser-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # Keep Chaotic's nixpkgs pin so its CachyOS kernel matches the binaries
    # available in its cache.
    chaotic.url = "github:chaotic-cx/nyx/nyxpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    nix-linux-builder.url = "github:input-output-hk/nix-linux-builder";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    blitzcrank = {
      url = "github:zekurio/blitzcrank";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # Keep Orianna's own nixpkgs pin. Its node_modules hash only holds for
    # that pin's Bun, and ours moves on with each flake.lock bump.
    orianna.url = "github:zekurio/orianna";
    alloy = {
      url = "github:zekurio/alloy";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    anvil = {
      url = "github:zekurio/anvil";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    configarr = {
      # v1.30.2 pins the recyclarr config-templates repo to the last
      # includes/-compatible revision; upstream v8 removed them and crashed
      # every run (raydak-labs/configarr#504).
      url = "github:raydak-labs/configarr/v1.30.2";
    };

    # Keep fluxer-nix's own nixpkgs pin. No cache serves its packages, and
    # following ours would rebuild every Fluxer service, with full LTO, on
    # each weekly flake.lock bump.
    fluxer-nix.url = "github:zekurio/fluxer-nix";
    # Keep silo-nix's own nixpkgs pin. zekurio.cachix.org serves silo-server
    # and silo-ffmpeg built against that pin; following ours would miss the
    # cache and compile FFmpeg locally.
    silo-nix.url = "github:zekurio/silo-nix";
    autoaspm = {
      url = "git+https://git.notthebe.ee/notthebee/AutoASPM";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    cpu-microcodes = {
      url = "github:platomav/CPUMicrocodes/0be0bd7b6a3ec1f1b59562729f1ce14b9569b697";
      flake = false;
    };
    ucodenix = {
      url = "github:e-tho/ucodenix";
      inputs.cpu-microcodes.follows = "cpu-microcodes";
    };
  };

  # Every .nix file under a directory of ./modules is a module of that
  # directory's class, so a system is the import-tree of its directories.
  # import-tree skips _-prefixed files, which are package expressions for
  # callPackage.
  outputs = inputs @ {
    self,
    nixpkgs-unstable,
    nix-darwin,
    import-tree,
    ...
  }: let
    forAllSystems = nixpkgs-unstable.lib.genAttrs [
      "x86_64-linux"
      "aarch64-darwin"
    ];
    pkgsFor = system: import nixpkgs-unstable {inherit system;};
    specialArgs = {inherit inputs;};
  in {
    nixosConfigurations = {
      adam = nixpkgs-unstable.lib.nixosSystem {
        inherit specialArgs;
        modules = [
          (import-tree [
            ./modules/common
            ./modules/nixos
            ./modules/hosts/adam
            ./modules/homelab
          ])
        ];
      };

      lilith = nixpkgs-unstable.lib.nixosSystem {
        inherit specialArgs;
        modules = [
          (import-tree [
            ./modules/common
            ./modules/nixos
            ./modules/hosts/lilith
          ])
        ];
      };
    };

    darwinConfigurations.sachiel = nix-darwin.lib.darwinSystem {
      inherit specialArgs;
      modules = [
        (import-tree [
          ./modules/common
          ./modules/darwin
          ./modules/hosts/sachiel
        ])
      ];
    };

    # The user modules of both platforms import this into Home Manager.
    homeModules.zekurio = import-tree ./modules/home/zekurio;

    # `nix flake check` evaluates the NixOS hosts itself; these cover what it
    # skips and test the Guile helper scripts on both platforms.
    checks = forAllSystems (system: let
      pkgs = pkgsFor system;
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
      nixpkgs-unstable.lib.optionalAttrs (system == "x86_64-linux") {
        # darwinConfigurations is not a standard output, so the check would
        # never evaluate sachiel. Its derivation path is enough; building it
        # needs a Mac.
        sachiel =
          pkgs.writeText "sachiel-drv-path" (builtins.unsafeDiscardStringContext
            self.darwinConfigurations.sachiel.system.drvPath);
      }
      // {
        guile-scripts =
          pkgs.runCommand "guile-scripts-test" {
            nativeBuildInputs = [guileEnv];
          } ''
            export HOME=$(mktemp -d)
            export TMPDIR="$HOME"
            export GUILE_AUTO_COMPILE=0
            # Keep GUILE_LOAD_COMPILED_PATH unset during compile checks so
            # -Warity-mismatch reads module sources cleanly.
            export GUILE_LOAD_PATH="${guileEnv}/${pkgs.guile.siteDir}"

            compile_dir=$(mktemp -d)
            compile_check() {
              local dir="$1"
              local file="$2"
              local err="$compile_dir/$file.err"
              guild compile -W3 -L "$dir" -o "$compile_dir/$file.go" "$dir/$file" 2>"$err"
              if [ -s "$err" ]; then
                cat "$err" >&2
                exit 1
              fi
            }

            compile_check ${./modules/home/zekurio/cli/agents} merge_json.scm
            compile_check ${./modules/home/zekurio/cli/agents} test_merge_json.scm
            compile_check ${./modules/homelab} servarr_auth.scm
            compile_check ${./modules/homelab} test_servarr_auth.scm
            compile_check ${./modules/homelab/services/aurral} aurral_provision.scm
            compile_check ${./modules/homelab/services/aurral} test_aurral_provision.scm
            compile_check ${./modules/hosts/lilith/hdr} hdr_mode.scm
            compile_check ${./modules/hosts/lilith/hdr} test_hdr_mode.scm
            compile_check ${./modules/hosts/lilith/dux-theme} feishin_shade.scm
            compile_check ${./modules/hosts/lilith/dux-theme} test_feishin_shade.scm

            guile --no-auto-compile -L ${./modules/home/zekurio/cli/agents} -s ${./modules/home/zekurio/cli/agents}/test_merge_json.scm
            guile --no-auto-compile -L ${./modules/homelab} -s ${./modules/homelab}/test_servarr_auth.scm
            guile --no-auto-compile -L ${./modules/homelab/services/aurral} -s ${./modules/homelab/services/aurral}/test_aurral_provision.scm
            guile --no-auto-compile -L ${./modules/hosts/lilith/hdr} -s ${./modules/hosts/lilith/hdr}/test_hdr_mode.scm
            guile --no-auto-compile -L ${./modules/hosts/lilith/dux-theme} -s ${./modules/hosts/lilith/dux-theme}/test_feishin_shade.scm
            touch $out
          '';

        agent-versions =
          pkgs.runCommand "agent-versions-test" {
            nativeBuildInputs = [pkgs.python3];
          } ''
            export PYTHONDONTWRITEBYTECODE=1
            python3 ${./modules/home/zekurio/cli/agents}/test-update-versions.py
            touch $out
          '';
      });

    formatter = forAllSystems (system: let
      pkgs = pkgsFor system;
    in
      pkgs.writeShellApplication {
        name = "nix-fmt";
        runtimeInputs = [pkgs.alejandra];
        text = ''
          # Format the whole tree when `nix fmt` is called without paths,
          # but honour the paths it passes when it does.
          if [ "$#" -eq 0 ]; then
            set -- .
          fi
          exec alejandra "$@"
        '';
      });
  };
}
