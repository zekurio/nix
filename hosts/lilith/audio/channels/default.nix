{pkgs, ...}: let
  channels = [
    {
      nodeName = "channel-game";
      description = "Game";
      icon = "input-gaming";
    }
    {
      nodeName = "channel-voice";
      description = "Voice Chat";
      icon = "audio-headset";
    }
    {
      nodeName = "channel-browser";
      description = "Browser";
      icon = "web-browser";
    }
    {
      nodeName = "channel-system";
      description = "System";
      icon = "audio-card";
    }
    {
      nodeName = "channel-music";
      description = "Music";
      icon = "audio-x-generic";
    }
  ];

  mkChannelLoopback = ch: {
    name = "libpipewire-module-loopback";
    args = {
      "node.description" = ch.description;
      "audio.position" = ["FL" "FR"];
      "capture.props" = {
        "node.name" = ch.nodeName;
        "node.nick" = ch.description;
        "node.description" = ch.description;
        "media.class" = "Audio/Sink";
        "device.icon-name" = ch.icon;
        # Stay below physical sinks (Wave3 Sink is 1000) so the real output
        # stays the default master sink for volume keys and output switching.
        "priority.session" = 500;
        # Apply sink volume to monitor ports as well; audio-channels.lua also
        # mirrors the playback leg's volume and mute onto monitorVolumes and
        # monitorMute so recorders (GSR) hear the same channel mix as DMS.
        "monitor.channel-volumes" = true;
        "audio.channel.virtual" = true;
        "audio.channel.playback-node" = "loopback_output.${ch.nodeName}";
      };
      "playback.props" = {
        "node.name" = "loopback_output.${ch.nodeName}";
        "node.nick" = "${ch.description} Output";
        "node.description" = "${ch.description} Output";
        "node.passive" = true;
        "node.linger" = true;
        "audio.channel.playback" = true;
        "audio.channel.sink" = ch.nodeName;
      };
    };
  };

  channelsConfig."context.modules" = map mkChannelLoopback channels;

  audioChannelsScript = pkgs.runCommand "wireplumber-audio-channels" {} ''
    install -Dm644 ${./audio-channels.lua} \
      $out/share/wireplumber/scripts/audio-channels.lua
  '';
in {
  services.pipewire = {
    extraConfig.pipewire."52-audio-channels" = channelsConfig;

    wireplumber = {
      configPackages = [audioChannelsScript];
      extraConfig."52-audio-channels" = {
        "wireplumber.components" = [
          {
            name = "audio-channels.lua";
            type = "script/lua";
            provides = "custom.audio-channels";
          }
        ];
        "wireplumber.profiles".main."custom.audio-channels" = "required";
      };
    };
  };

  # Reload PipeWire (and WirePlumber via BindsTo) when the virtual channel
  # definitions change, and reload WirePlumber when the Lua routing/sync script
  # changes, so switches pick them up without a manual restart.
  systemd.user.services.pipewire.restartTriggers = [
    ((pkgs.formats.json {}).generate "52-audio-channels.conf" channelsConfig)
  ];
  systemd.user.services.wireplumber.restartTriggers = [audioChannelsScript];
}
