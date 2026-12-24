-- Auto-routes desktop playback streams into virtual audio channels
-- (Game, Voice Chat, Browser, Music, System) while letting explicit app
-- targets and manual mixer moves take precedence.

local lutils = require("linking-utils")
local cutils = require("common-utils")
local futils = require("filter-utils")
local log = Log.open_topic("s-audio-channels")

local clients_om = ObjectManager {
  Interest { type = "client" },
}
clients_om:activate()

local function any_match(haystack, patterns)
  if not haystack or haystack == "" then
    return false
  end
  for _, pat in ipairs(patterns) do
    if haystack:find(pat) then
      return true
    end
  end
  return false
end

local voice_patterns = {
  "legcord",
  "fluxer",
  "discord",
  "vesktop",
  "armcord",
  "dorion",
  "equibop",
  "teamspeak",
  "ts3client",
  "mumble",
  "telegram",
  "signal%-desktop",
  "zoom",
  "webrtc",
}

local music_patterns = {
  "sonora",
  "spotify",
  "feishin",
  "tidal",
  "cider",
  "ncspot",
  "rhythmbox",
  "amberol",
  "lollypop",
  "strawberry",
  "deadbeef",
  "cmus",
  "mpd",
}

local game_patterns = {
  "%.exe",
  "wine64%-preloader",
  "wine%-preloader",
  "wineserver",
  "proton",
  "steamapps",
  "gamescope",
  "umu%-run",
  "heroic",
  "faugus",
  "r2modman",
  "retroarch",
  "lutris",
  "minecraft",
  "fmod",
  "openal",
  "wwise",
}

local browser_patterns = {
  "helium",
  "firefox",
  "librewolf",
  "zen%-browser",
  "chromium",
  "google%-chrome",
  "brave",
  "vivaldi",
  "opera",
  "epiphany",
}

local function collect_client_tokens(node_props)
  local parts = {}
  local cid = tonumber(node_props["client.id"])
  local pid = node_props["application.process.id"]

  -- Match sibling clients from the same PID as well as the direct client:
  -- apps like Sonora open a named client ("Sonora") alongside a separate
  -- cpal playback client ("cpal-pulseaudio-<pid>").
  for client in clients_om:iterate { type = "client" } do
    local cprops = client.properties
    local match_id = cid and (tonumber(cprops["object.id"]) == cid or client["bound-id"] == cid)
    local match_pid = pid and cprops["application.process.id"] == pid
    if match_id or match_pid then
      for _, key in ipairs({
        "application.name",
        "application.process.binary",
        "application.icon-name",
        "application.id",
      }) do
        local val = cprops[key]
        if val and val ~= "" then
          table.insert(parts, tostring(val):lower())
        end
      end
    end
  end

  return parts
end

local function pick_channel(node_props)
  local role = (node_props["media.role"] or ""):lower()
  local app = (node_props["application.name"] or ""):lower()

  local parts = collect_client_tokens(node_props)
  for _, key in ipairs({
    "application.name",
    "application.process.binary",
    "application.icon-name",
    "application.id",
    "node.name",
    "media.name",
  }) do
    local val = node_props[key]
    if val and val ~= "" then
      table.insert(parts, tostring(val):lower())
    end
  end
  local combined = table.concat(parts, "\n")

  -- Match voice and games before browsers so Electron apps (Legcord,
  -- Fluxer, Heroic) do not fall into Chromium browser rules. Check app
  -- rules before media.role because many non-music apps set a generic
  -- media.role = "Music".
  if role == "communication" or role == "phone" or any_match(combined, voice_patterns) then
    return "channel-voice"
  end
  if any_match(combined, music_patterns) then
    return "channel-music"
  end
  if role == "game" or app == "game" or any_match(combined, game_patterns) then
    return "channel-game"
  end
  if any_match(combined, browser_patterns) then
    return "channel-browser"
  end

  return "channel-system"
end

local function find_sink_by_name(om, si, si_props, node_name)
  local target_direction = cutils.getTargetDirection(si_props)
  for lnkbl in om:iterate { type = "SiLinkable" } do
    local target_props = lnkbl.properties
    if target_props["node.name"] == node_name
        and target_props["item.node.direction"] == target_direction
        and lutils.canLink(si_props, lnkbl) then
      local passthrough_compatible, can_passthrough =
        lutils.checkPassthroughCompatibility(si, lnkbl)
      if passthrough_compatible then
        return lnkbl, can_passthrough
      end
    end
  end
  return nil, false
end

local function is_excluded_physical_sink(lnkbl)
  local target_props = lnkbl.properties
  if target_props["node.name"] == "null-sink-for-wave3-source" then
    return true
  end
  local target_node = lnkbl:get_associated_proxy("node")
  local target_node_props = target_node and target_node.properties or target_props
  return cutils.parseBool(target_node_props["audio.channel.virtual"])
end

local function find_best_physical_sink(om, si, si_props)
  local target_direction = cutils.getTargetDirection(si_props)
  local target_picked = nil
  local target_can_passthrough = false
  local target_priority = -1
  local target_plugged = -1

  for lnkbl in om:iterate {
    type = "SiLinkable",
    Constraint { "item.node.type", "=", "device" },
    Constraint { "item.node.direction", "=", target_direction },
    Constraint { "media.type", "=", si_props["media.type"] },
  } do
    local target_props = lnkbl.properties
    local target_node = lnkbl:get_associated_proxy("node")
    local target_node_props = target_node and target_node.properties or target_props
    local link_group = target_node_props["node.link-group"]

    if is_excluded_physical_sink(lnkbl) then
      goto skip
    end
    if link_group ~= nil and futils.is_filter_smart(target_direction, link_group) then
      goto skip
    end
    if not lutils.canLink(si_props, lnkbl) then
      goto skip
    end
    if not lutils.haveAvailableRoutes(target_props) then
      goto skip
    end
    local passthrough_compatible, can_passthrough =
      lutils.checkPassthroughCompatibility(si, lnkbl)
    if not passthrough_compatible then
      goto skip
    end

    local priority = tonumber(target_props["priority.session"]) or 0
    local plugged = tonumber(target_props["item.plugged.usec"]) or 0
    if target_picked == nil
        or priority > target_priority
        or (priority == target_priority and plugged > target_plugged) then
      target_picked = lnkbl
      target_can_passthrough = can_passthrough
      target_priority = priority
      target_plugged = plugged
    end
    ::skip::
  end

  return target_picked, target_can_passthrough
end

SimpleEventHook {
  name = "linking/audio-channels",
  after = {
    "linking/find-defined-target",
    "linking/find-filter-target",
    "linking/find-media-role-target",
    "linking/find-media-role-sink-target",
  },
  before = "linking/find-default-target",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-target" },
    },
  },
  execute = function(event)
    local _, om, si, si_props, si_flags, target =
      lutils:unwrap_select_target_event(event)

    if target then
      return
    end

    local node = si:get_associated_proxy("node")
    if not node then
      return
    end
    local node_props = node.properties
    if node_props["media.class"] ~= "Stream/Output/Audio" then
      return
    end

    -- Our 5 virtual channel playback legs normally follow the default
    -- physical sink via find-default-target. Guard against feedback loops
    -- if a virtual channel (or the Wave3 dummy sink) is ever set as default.
    if cutils.parseBool(node_props["audio.channel.playback"]) then
      local def = lutils.findDefaultLinkable(si)
      if def and not is_excluded_physical_sink(def) then
        return
      end
      local best, best_passthrough = find_best_physical_sink(om, si, si_props)
      if best then
        log:info(si, "redirecting channel loopback to physical sink: "
          .. tostring(best.properties["node.name"]))
        si_flags.can_passthrough = best_passthrough
        event:set_data("target", best)
      end
      return
    end

    -- Do not reroute internal filter-chain / loopback nodes.
    if node_props["node.link-group"] ~= nil then
      return
    end

    local channel_name = pick_channel(node_props)
    local chosen, can_passthrough = find_sink_by_name(om, si, si_props, channel_name)
    if chosen then
      log:info(si, string.format("routing %s -> %s",
        tostring(node_props["application.name"] or node_props["node.name"]),
        channel_name))
      si_flags.can_passthrough = can_passthrough
      event:set_data("target", chosen)
    end
  end,
}:register()

-- DMS exposes channel volume sliders on the loopback playback streams
-- (loopback_output.channel-*), which sit downstream of each virtual sink's
-- monitor ports. Mirror each playback leg's volume and mute onto its paired
-- sink's monitorVolumes and monitorMute so captures like GPU Screen Recorder
-- match the mix heard on the physical output.
local function sync_monitor_volume(playback_node, sink_node)
  if not playback_node or not sink_node then
    return
  end

  local volume = 1.0
  local mute = nil
  local channel_volumes = nil

  for p in playback_node:iterate_params("Props") do
    local props = cutils.parseParam(p, "Props")
    if props then
      if props.volume ~= nil then
        volume = props.volume
      end
      if props.mute ~= nil then
        mute = props.mute
      end
      if type(props.channelVolumes) == "table" and #props.channelVolumes > 0 then
        channel_volumes = props.channelVolumes
      end
    end
  end

  local out_props = {
    "Spa:Pod:Object:Param:Props", "Props",
  }
  local has_any = false

  if mute ~= nil then
    out_props.monitorMute = mute
    has_any = true
  end

  if channel_volumes then
    local scaled = { "Spa:Float" }
    for i = 1, #channel_volumes do
      scaled[i + 1] = channel_volumes[i] * volume
    end
    out_props.monitorVolumes = Pod.Array(scaled)
    has_any = true
  end

  if has_any then
    sink_node:set_param("Props", Pod.Object(out_props))
  end
end

SimpleEventHook {
  name = "node/audio-channels-sync-monitor-volume",
  after = {
    "node/restore-stream",
  },
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "node-params-changed" },
      Constraint { "event.subject.param-id", "=", "Props" },
      Constraint { "audio.channel.playback", "=", "true" },
    },
    EventInterest {
      Constraint { "event.type", "=", "node-added" },
      Constraint { "audio.channel.playback", "=", "true" },
    },
    EventInterest {
      Constraint { "event.type", "=", "node-added" },
      Constraint { "audio.channel.virtual", "=", "true" },
    },
  },
  execute = function(event)
    local node = event:get_subject()
    if not node then
      return
    end
    local node_props = node.properties
    local source = event:get_source()
    local nodes_om = source:call("get-object-manager", "node")
    if not nodes_om then
      return
    end

    if cutils.parseBool(node_props["audio.channel.playback"]) then
      local sink_name = node_props["audio.channel.sink"]
      if not sink_name then
        return
      end
      local sink_node = nodes_om:lookup {
        Constraint { "node.name", "=", sink_name, type = "pw" },
      }
      sync_monitor_volume(node, sink_node)
    elseif cutils.parseBool(node_props["audio.channel.virtual"]) then
      local playback_name = node_props["audio.channel.playback-node"]
      if not playback_name then
        return
      end
      local playback_node = nodes_om:lookup {
        Constraint { "node.name", "=", playback_name, type = "pw" },
      }
      sync_monitor_volume(playback_node, node)
    end
  end,
}:register()
