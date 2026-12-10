{
  config,
  pkgs,
  ...
}: let
  # jmansar's workaround for the Wave's microphone going silent when
  # playback starts before capture. Headphones on the mic's jack trigger it.
  wavexlr-on-linux-cfg = pkgs.fetchFromGitHub {
    owner = "jmansar";
    repo = "wavexlr-on-linux-cfg";
    rev = "b9385e12358726fa530570881cee7c5d4d493413";
    hash = "sha256-Z5uCgTGh62QIRBQ5Aj2IpsxZgjKyTY5Zbgq0M5WoW48=";
  };
  waveDeviceFix = pkgs.runCommand "wireplumber-wavedevicefix" {} ''
    install -Dm644 ${wavexlr-on-linux-cfg}/files/cfg1/wavedevicefix.lua \
      $out/share/wireplumber/scripts/wavedevicefix.lua
  '';
  sourceName = "wave3-source";
  waveNoiseCancelConfig = (pkgs.formats.json {}).generate "51-elgato-wave3-noise-cancelling.conf" {
    "context.modules" = [
      {
        name = "libpipewire-module-filter-chain";
        args = {
          "node.description" = "Elgato Wave 3 Noise Cancelling";
          "media.name" = "Elgato Wave 3 Noise Cancelling";
          "filter.graph".nodes = [
            {
              type = "ladspa";
              name = "DeepFilter Mono";
              plugin = "libdeep_filter_ladspa";
              label = "deep_filter_mono";
              # Upstream's 100 dB default is unlimited and clips soft tails;
              # 18-24 dB is medium, 30 dB keeps strong suppression without pumping.
              control."Attenuation Limit (dB)" = 30;
            }
          ];
          # DeepFilterNet's model is fixed to 48 kHz mono, matching the Wave:3.
          "audio.rate" = 48000;
          "audio.channels" = 1;
          "audio.position" = ["MONO"];
          # Keep the capture leg passive so DeepFilterNet only runs while an app
          # records from the filtered source, even though wavedevicefix.lua keeps
          # wave3-source active at all times. Linger without falling back so a
          # WirePlumber restart after resume re-links to wave3-source instead of
          # destroying the filter or grabbing the onboard mic.
          "capture.props" = {
            "node.name" = "effect_input.wave3-noise-cancelling";
            "node.passive" = true;
            "target.object" = sourceName;
            "node.dont-fallback" = true;
            "node.dont-move" = true;
            "node.linger" = true;
          };
          # Outrank wave3-source (priority.session 2100) so WirePlumber selects
          # the filtered source as the default microphone.
          "playback.props" = {
            "node.name" = "wave3-source-nc";
            "node.nick" = "Elgato Wave 3 (NC)";
            "media.class" = "Audio/Source";
            "device.icon-name" = "audio-input-microphone";
            "priority.session" = 2200;
          };
        };
      }
    ];
  };
  waveNoiseCancel =
    pkgs.runCommand "pipewire-wave3-noise-cancelling" {
      passthru.requiredLadspaPackages = [pkgs.deepfilternet];
    } ''
      install -Dm644 ${waveNoiseCancelConfig} \
        $out/share/pipewire/filter-chain.conf.d/51-elgato-wave3-noise-cancelling.conf
    '';
  runtimeDir = "/run/user/${toString config.users.users.zekurio.uid}";
  sleepTargets = [
    "suspend.target"
    "hibernate.target"
    "hybrid-sleep.target"
    "suspend-then-hibernate.target"
  ];
in {
  # The script links the mic to a null sink so capture is always running,
  # then creates the playback sink itself, named "Wave3 Sink", once capture
  # has run for 1.5 s. WirePlumber's own playback node for the device is
  # disabled, and the source is renamed to the name the script waits for.
  # Upstream's files/cfg1/51-wave3.conf, translated.
  services.pipewire = {
    configPackages = [waveNoiseCancel];
    wireplumber = {
      configPackages = [waveDeviceFix];
      extraConfig."51-elgato-wave3" = {
        "wireplumber.components" = [
          {
            name = "wavedevicefix.lua";
            type = "script/lua";
            provides = "custom.wave3fix";
            arguments.device = "wave3";
          }
        ];
        "wireplumber.profiles".main."custom.wave3fix" = "required";
        "monitor.alsa.rules" = [
          {
            matches = [{"node.name" = "~alsa_output.usb-Elgato_Systems_Elgato_Wave_3_*";}];
            actions.update-props."node.disabled" = true;
          }
          {
            matches = [{"node.name" = "~alsa_input.usb-Elgato_Systems_Elgato_Wave_3_*";}];
            actions.update-props."node.name" = sourceName;
          }
        ];
      };
    };
  };

  # PipeWire ships filter-chain.service disabled; attach it to pipewire.service
  # like wireplumber.service so DeepFilterNet runs isolated from the main daemon.
  systemd.user.services.filter-chain = {
    wantedBy = ["pipewire.service"];
    restartTriggers = [waveNoiseCancel];
  };

  # Resume resets the Wave:3 over USB without removing its PipeWire node, so
  # wavedevicefix.lua never re-runs and Wave3 Sink stays active across the
  # reset, re-triggering the silent-mic bug.
  systemd.services.wave3-resume = {
    description = "Restart WirePlumber after resume for Elgato Wave:3";
    wantedBy = sleepTargets;
    after = sleepTargets;
    unitConfig.ConditionPathExists = "${runtimeDir}/bus";
    environment.XDG_RUNTIME_DIR = runtimeDir;
    serviceConfig = {
      Type = "oneshot";
      User = "zekurio";
      ExecStart = "${config.systemd.package}/bin/systemctl --user try-restart wireplumber.service";
    };
  };
}
