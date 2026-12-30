{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.configarr;
  # TRaSH's German profiles, plus a UHD clone of each.
  profiles = {
    normal = "[German] HD Bluray + WEB";
    normalUhd = "[German] UHD+HD Bluray + WEB";
    anime = "[German] Anime HD Bluray + WEB";
    animeUhd = "[German] Anime UHD+HD Bluray + WEB";
  };
  forNormal = score: {
    normal = score;
    normalUhd = score;
  };
  forAnime = score: {
    anime = score;
    animeUhd = score;
  };
  forUhd = score: {
    normalUhd = score;
    animeUhd = score;
  };
  forAll = score: forNormal score // forAnime score;

  # Score of each custom format per profile, with the trash ID of the format in
  # either app.
  scores = [
    {
      # Anime Remux, defined in customFormatDefinitions below.
      sonarr = "sonarr-remux";
      radarr = "radarr-remux";
      scores = forAnime remuxScore;
    }
    {
      # German 2160p Booster
      sonarr = "b493cd40d8a3bbf2839127a706bdb673";
      radarr = "cc7b1e64e2513a6a271090cdfafaeb55";
      scores = forUhd 9000;
    }
    {
      # 2160p
      sonarr = "1bef6c151fa35093015b0bfef18279e5";
      radarr = "fb392fb0d61a010ae38e49ceaa24a1ef";
      scores = forUhd 100;
    }

    # Use TRaSH's recommended HDR scores on every profile.
    {
      # HDR
      sonarr = "505d871304820ba7106b693be6fe4a9e";
      radarr = "493b6d1dbec3c3364c59d7607f7e3405";
      scores = forAll 500;
    }
    {
      # DV Boost
      sonarr = "7c3a61a9c6cb04f52f1544be6d44a026";
      radarr = "b337d6812e06c200ec9a2d3cfa9d20a7";
      scores = forAll 1000;
    }
    {
      # HDR10+ Boost
      sonarr = "0c4b99df9206d2cfac3c05ab897dd62a";
      radarr = "caa37d0df9c348912df1fb1d88f9273a";
      scores = forAll 100;
    }
    {
      # DV (w/o HDR fallback)
      sonarr = "9b27ab6498ec0f31a3353992e19434ca";
      radarr = "923b6abef9b17f937fab56cfcf89e1f1";
      scores = forAll (-10000);
    }

    # Soft-penalize 2160p SDR instead of TRaSH's -35000 hard block. -3000
    # clears the highest German release-group tier (+2900) so any 2160p HDR/DV
    # release beats any 2160p SDR release, including untagged scene rips,
    # while keeping 2160p SDR as a fallback when no HDR release exists and
    # leaving English 2160p vs German 1080p untouched.
    {
      # SDR
      sonarr = "2016d1676f5ee13a5b7257ff86ac9a93";
      radarr = "9c38ebb7384dada637be8899efa68e6f";
      scores = forUhd (-3000);
    }

    # Of TRaSH's two mutually exclusive x265 blockers, only "x265 (HD)" is
    # scored: penalize HEVC at HD resolutions for live action, where x264 is
    # preferred. Anime stays neutral on both: fansub and BD encode groups ship
    # HEVC 10-bit as their primary format, so a penalty below the profile's
    # min_format_score of 0 would reject most of what is actually released.
    # The explicit 0 for "x265 (no HDR/DV)" is needed because the German
    # templates assign it -35000 in both the german and german-anime score
    # sets.
    {
      # x265 (HD)
      sonarr = "47435ece6b99a0b477caf360e79ba0bb";
      radarr = "dc98083864ea246d05a42df0d05f81cc";
      scores = forNormal (-35000) // forAnime 0;
    }
    {
      # x265 (no HDR/DV)
      sonarr = "9b64dff695c2115facf1b6ea59c9bd07";
      radarr = "839bea857ed2c0a8e084f3cbdbd65ecb";
      scores = forAll 0;
    }
  ];

  # Accepted qualities, best first. Keep 720p out; target 1080p and up. The UHD
  # profiles put their 2160p qualities ahead of the HD ones.
  qualities = {
    sonarr = {
      normal = ["Bluray-1080p" "WEBRip-1080p" "WEBDL-1080p"];
      normalUhd = ["Bluray-2160p" "WEBRip-2160p" "WEBDL-2160p"];
      anime = ["WEBDL-1080p" "WEBRip-1080p" "Bluray-1080p" "Bluray-1080p Remux"];
      animeUhd = ["WEBDL-2160p" "WEBRip-2160p" "Bluray-2160p" "Bluray-2160p Remux"];
    };
    radarr = {
      normal = ["Bluray-1080p" "WEBRip-1080p" "WEBDL-1080p"];
      normalUhd = ["Bluray-2160p" "WEBDL-2160p" "WEBRip-2160p"];
      anime = ["Remux-1080p" "Bluray-1080p" "WEBRip-1080p" "WEBDL-1080p"];
      animeUhd = ["Remux-2160p" "Bluray-2160p" "WEBDL-2160p" "WEBRip-2160p"];
    };
  };

  # Only the anime profiles allow remuxes; live-action ones are too large for
  # what they add. TRaSH has release-group tiers for remuxes, but no generic
  # format for the remux quality itself. Keep the qualities merged so their
  # language/group scores remain authoritative, then add enough of a bonus to
  # prefer a remux at the same resolution, all else being equal.
  # The UHD profiles' 9000-point resolution boost still wins over this bonus,
  # so it alone cannot make a 1080p remux displace a 2160p encode.
  remuxScore = 5000;
  mkRemuxFormat = app: specification: {
    trash_id = "${app}-remux";
    trash_scores.default = remuxScore;
    trash_description = "Prefer ${lib.toSentenceCase app} remuxes within a resolution";
    # Configarr matches existing formats by name; keep this name so the
    # already-synced format receives the new scores.
    name = "Anime Remux";
    includeCustomFormatWhenRenaming = false;
    specifications = [
      ({
          name = "Remux";
          negate = false;
          required = true;
        }
        // specification)
    ];
  };

  # The built-in metadata refresh runs on a rolling interval, including at
  # night. Queue the disk scan separately. Omitting the ID scans every title.
  rescan = app: command: startAt: {
    description = "Rescan the ${app} media library";
    inherit startAt;
    after = ["${app}.service"];
    requires = ["${app}.service"];
    serviceConfig = {
      Type = "oneshot";
      DynamicUser = true;
      LoadCredential = "api-key:${config.sops.secrets."${app}_api_key".path}";
    };
    script = ''
      printf 'X-Api-Key: %s\n' "$(<"$CREDENTIALS_DIRECTORY/api-key")" |
        ${lib.getExe pkgs.curl} --fail --silent --show-error --max-time 30 --output /dev/null \
          --header @- --json '{"name":"${command}"}' \
          ${lib.escapeShellArg "${config.services.homelab.${app}.baseUrl}/api/v3/command"}
    '';
  };

  mkInstance = app: settings:
    {
      base_url = config.services.homelab.${app}.baseUrl;
      api_key = "!env ${lib.toUpper app}_API_KEY";
      media_management.rescanAfterRefresh = "afterManual";
      include = map (template: {
        inherit template;
        source = "TRASH";
      }) (lib.attrValues settings.templates);
      cloneQualityProfiles = [
        {
          from = profiles.normal;
          to = profiles.normalUhd;
        }
        {
          from = profiles.anime;
          to = profiles.animeUhd;
        }
      ];
      custom_formats =
        map (format: {
          trash_ids = [format.${app}];
          assign_scores_to =
            lib.mapAttrsToList (profile: score: {
              name = profiles.${profile};
              inherit score;
            })
            format.scores;
        })
        scores;
      quality_profiles =
        lib.mapAttrsToList (profile: accepted: {
          name = profiles.${profile};
          qualities = [
            {
              name = "Merged QPs";
              qualities = accepted;
            }
          ];
        }) (qualities.${app}
          // {
            normalUhd = qualities.${app}.normalUhd ++ qualities.${app}.normal;
            animeUhd = qualities.${app}.animeUhd ++ qualities.${app}.anime;
          });
    }
    // removeAttrs settings ["templates"];

  settings = {
    trashRevision = "34e6a8cc67621052a6903dcc912eb515332fb3b8";
    # Last recyclarr/config-templates commit with the legacy includes/ layout
    # configarr loads; v8 removed them on master and crashed every run
    # (raydak-labs/configarr#504). Upstream v1.30.2 pins this same SHA by
    # default, but its Nix package still builds v1.30.1, so pin here.
    recyclarrRevision = "4ae377bb704fc7fd69a544ad04e91357e0b09f62";
    telemetry = false;

    # Radarr marks a remux with a quality modifier and Sonarr with its own
    # source, so each instance needs its own format.
    customFormatDefinitions = [
      (mkRemuxFormat "radarr" {
        implementation = "QualityModifierSpecification";
        fields.value = 5;
      })
      (mkRemuxFormat "sonarr" {
        implementation = "SourceSpecification";
        fields.value = 7; # BlurayRaw
      })
    ];

    sonarr.sonarr = mkInstance "sonarr" {
      templates = {
        normal = "dca7e5e9e99c703bcbdaaa471dd40e98"; # [German] HD Bluray + WEB
        anime = "6fe5937e1dcc2269e23b49eb46dfe6d6"; # [German] Anime HD Bluray + WEB
      };
      # Configarr resolves TRaSH naming presets only at instance level.
      media_naming = {
        series = "default";
        season = "default";
        episodes.rename = true;
      };
      # TRaSH has no file preset this lean, so set the formats directly.
      # Keep only Quality Full (which preserves Proper/Repack on rescans)
      # and the -Release Group suffix Sonarr parses back from disk.
      media_naming_api = {
        replaceIllegalCharacters = true;
        multiEpisodeStyle = 5; # Prefixed Range, as recommended by TRaSH.
        standardEpisodeFormat = "{Series CleanTitle} - S{season:00}E{episode:00} - {Episode CleanTitle:60} {[Quality Full]}{-Release Group}";
        dailyEpisodeFormat = "{Series CleanTitle} - {Air-Date} - {Episode CleanTitle:60} {[Quality Full]}{-Release Group}";
        animeEpisodeFormat = "{Series CleanTitle} - S{season:00}E{episode:00} - {Episode CleanTitle:60} {[Quality Full]}{-Release Group}";
      };
    };

    radarr.radarr = mkInstance "radarr" {
      templates = {
        normal = "2b90e905c99490edc7c7a5787443748b"; # [German] HD Bluray + WEB
        anime = "bf3cc2e99ad9a804a9b0d0e538e1fbba"; # [German] Anime HD Bluray + WEB
      };
      media_naming = {
        folder = "default";
        movie.rename = true;
      };
      # Same reduction as the Sonarr formats above. Edition tags stay
      # inside the token prefix so movies without an edition omit the
      # separator cleanly.
      media_naming_api = {
        replaceIllegalCharacters = true;
        standardMovieFormat = "{Movie CleanTitle} {(Release Year)}{ - Edition Tags} {[Quality Full]}{-Release Group}";
      };
    };
  };

  # Both workarounds are for the 1.30.1 package that tag v1.30.2 still
  # builds: its pnpm deps hash no longer matches, and it predates the
  # recyclarrRevision pin above.
  upstream = inputs.configarr.packages.${pkgs.stdenv.hostPlatform.system}.default;
  package =
    lib.warnIf (upstream.version != "1.30.1")
    "modules/homelab/configarr.nix: configarr's package is now ${upstream.version}; drop the pnpmDeps hash override and the recyclarrRevision pin if it no longer needs them."
    (upstream.overrideAttrs (old: {
      pnpmDeps = old.pnpmDeps.overrideAttrs {
        outputHash = "sha256-auz4JyfHJAOF+baLfV391HgBTua4AJFfX4CtTPh+0Sw=";
      };
    }));
in {
  imports = [
    inputs.configarr.nixosModules.default
  ];

  options.services.homelab.configarr.enable =
    lib.mkEnableOption "Configarr synchronization for Sonarr and Radarr";

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.homelab.radarr.enable;
        message = "services.homelab.configarr requires services.homelab.radarr.";
      }
      {
        assertion = config.services.homelab.sonarr.enable;
        message = "services.homelab.configarr requires services.homelab.sonarr.";
      }
    ];

    services.configarr = {
      enable = true;
      inherit package;
      schedule = "*-*-* 08:45:00";
      environmentFile = config.sops.templates."configarr.env".path;
      # JSON is valid YAML apart from Configarr's !env tags, which must not be
      # quoted.
      config =
        builtins.replaceStrings
        [''"!env SONARR_API_KEY"'' ''"!env RADARR_API_KEY"'']
        ["!env SONARR_API_KEY" "!env RADARR_API_KEY"]
        (builtins.toJSON settings);
    };

    sops.templates."configarr.env" = {
      content = ''
        SONARR_API_KEY=${config.sops.placeholder.sonarr_api_key}
        RADARR_API_KEY=${config.sops.placeholder.radarr_api_key}
        STOP_ON_ERROR=true
        TZ=${config.time.timeZone}
      '';
      inherit (config.services.configarr) group;
      owner = config.services.configarr.user;
      mode = "0400";
    };

    sops.secrets = {
      radarr_api_key = {};
      sonarr_api_key = {};
    };

    systemd.services.sonarr-rescan = rescan "sonarr" "RescanSeries" "09:15";
    systemd.services.radarr-rescan = rescan "radarr" "RescanMovie" "09:45";

    systemd.services.configarr = {
      after = ["radarr.service" "sonarr.service"];
      wants = [
        "radarr.service"
        "sonarr.service"
      ];
    };
  };
}
