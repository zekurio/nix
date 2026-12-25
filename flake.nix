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
      "https://cache.zekurio.me/zekurio"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "cachix.cachix.org-1:eWNHQldwUO7G2VkjpnjDbWwy4KQ/HNxht7H4SSoMckM="
      "nixpkgs.cachix.org-1:q91R6hxbwFvDqTSDKwDAV4T5PxqXGxswD8vhONFMeOE="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "nyx-cache.chaotic.cx:dJxTrgMC3V3cFfyIiBQDQorG6k1LsqurH/srpMSq7qk="
      "zekurio:G+JTWo2guoIkJkulhc/yIuW5iP2HSihgqxYWofoTISg="
    ];
    download-buffer-size = 268435456;
  };

  inputs = {
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    sonora.url = "github:sonorahq/sonora/stable";
    import-tree.url = "github:vic/import-tree";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    preservation.url = "github:nix-community/preservation";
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
    blood-nix = {
      url = "github:grisetio/blood-nix";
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
    homebrew-core = {
      url = "github:Homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:Homebrew/homebrew-cask";
      flake = false;
    };
    homebrew-tap = {
      url = "github:nolight132/homebrew-tap";
      flake = false;
    };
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
    funkbild = {
      url = "github:elster-works/funkbild";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    configarr = {
      # v1.30.2 pins the recyclarr config-templates repo to the last
      # includes/-compatible revision; upstream v8 removed them and crashed
      # every run (raydak-labs/configarr#504).
      url = "github:raydak-labs/configarr/v1.30.2";
    };

    # Keep each project's nixpkgs pin so the store paths match the builds
    # their CI publishes to the binary cache, especially Fluxer's LTO builds and FFmpeg.
    fluxer-nix.url = "github:zekurio/fluxer-nix";
    lumen.url = "github:zekurio/lumen";
    silo-nix.url = "github:zekurio/silo-nix";
    autoaspm = {
      url = "git+https://git.notthebe.ee/notthebee/AutoASPM";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    pengvin = {
      url = "git+https://iris.radicle.network/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git?ref=main";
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

  outputs = inputs @ {
    self,
    nixpkgs-unstable,
    nix-darwin,
    import-tree,
    ...
  }: let
    inherit (nixpkgs-unstable) lib;

    # Every .nix file below the listed directories is a module, so adding a
    # file is enough to enable it on the hosts that list its directory.
    nixos = dirs:
      lib.nixosSystem {
        specialArgs = {inherit inputs;};
        modules = [(import-tree ([./modules/common ./modules/nixos] ++ dirs))];
      };
    darwin = dirs:
      nix-darwin.lib.darwinSystem {
        specialArgs = {inherit inputs;};
        modules = [(import-tree ([./modules/common ./modules/darwin] ++ dirs))];
      };

    forAllSystems = f:
      lib.genAttrs ["x86_64-linux" "aarch64-darwin"]
      (system: f nixpkgs-unstable.legacyPackages.${system});
  in {
    nixosConfigurations = {
      adam = nixos [./modules/server ./modules/homelab ./hosts/adam];
      shamshel = nixos [./modules/server ./modules/homelab ./hosts/shamshel];
      lilith = nixos [./hosts/lilith];
    };

    darwinConfigurations.sachiel = darwin [./hosts/sachiel];

    # modules/common/home-manager.nix imports this on both platforms.
    homeModules.zekurio = import-tree ./home;

    packages.x86_64-linux = let
      pkgs = import nixpkgs-unstable {
        system = "x86_64-linux";
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
        };
      };
    in {
      termux = pkgs.callPackage ./packages/termux {};
      termux-profile = pkgs.callPackage ./packages/termux/profile.nix {};
    };

    checks = forAllSystems (pkgs: import ./checks.nix {inherit self pkgs;});

    # Format the whole tree when `nix fmt` is called without paths, but
    # honour the paths it passes when it does.
    formatter = forAllSystems (pkgs:
      pkgs.writeShellApplication {
        name = "nix-fmt";
        runtimeInputs = [pkgs.alejandra];
        text = ''exec alejandra "''${@:-.}"'';
      });
  };
}
