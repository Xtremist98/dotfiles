-- WirePlumber user hook: force the parametric-EQ playback node onto a
-- physical device.
--
-- Background
-- ----------
-- The audio chain on this machine is:
--
--   app streams -> effect_input.virtual-surround-7.1-hesuvi (HeSuVi)
--               -> (HeSuVi playback, retargeted by laptop-audio-route)
--               -> eq_input / eq_bt_input (two parametric EQ chains)
--               -> eq_output / eq_bt_output
--               -> physical device (bluez / alsa / usb)
--
-- The two EQ playback nodes declare no node.target, so
-- linking/find-default-target resolves them to the *default sink*. When that
-- default is a virtual filter-chain sink (HeSuVi itself, or the HP
-- speaker-tuning chain), they would feed a DSP chain instead of a device.
-- With HeSuVi that is a feedback loop; with the speaker chain it
-- double-processes the audio.
--
-- Fix
-- ---
-- Pick the device ourselves, before linking/find-default-target runs:
--
--   1. If the default sink is a real device (KEF USB, HDMI, ...), use it.
--   2. Otherwise, if Bluetooth output exists, use the best bluez sink.
--   3. Otherwise use the built-in analog sink.
--   4. Last resort: the highest-priority real Audio/Sink.
--
-- This mirrors the routing policy in ~/.local/bin/laptop-audio-route:
-- headphones/buds keep the HeSuVi -> EQ chain, KEF stays direct, and the
-- speaker chain only exists for the internal speakers.
--
-- Note: lutils.haveAvailableRoutes() is deliberately NOT used here. On this
-- IDT 92HD91BXX codec the speaker Route reports "available = no" whenever the
-- headphone jack is occupied, which says nothing about whether the *active*
-- headphone route can be linked. The router already decides which physical
-- output is in use; this hook only has to avoid virtual nodes.

lutils = require ("linking-utils")
cutils = require ("common-utils")
log = Log.open_topic ("s-linking")

-- node.names of the parametric EQ playback nodes. eq_output is the
-- wired/headphone chain (headphone.txt). The eq_bt_* nodes are the four
-- selectable Bluetooth curves (hand-tuned plus three AutoEQ candidates);
-- the router picks one by moving the HeSuVi feed. See
-- ~/.config/pipewire/pipewire.conf.d/01-paramatric-eq.conf and the
-- 01-parametric-eq-buds-*.conf / 01-parametric-eq-soundcore.conf files.
local EQ_PLAYBACK_NODE_NAMES = {
  ["eq_output"] = true,
  ["eq_bt_output"] = true,
  ["eq_bt_ief_tamed_output"] = true,
  ["eq_bt_ief_site_output"] = true,
  ["eq_bt_ushape_output"] = true,
}

-- node.name of the built-in analog output.
local ANALOG_SINK_NAME = "alsa_output.pci-0000_00_1b.0.analog-stereo"

local function is_virtual (props)
  return cutils.parseBool (props ["node.virtual"]) or
      props ["node.link-group"] ~= nil
end

SimpleEventHook {
  name = "linking/find-device-target-for-eq",
  after = "linking/find-defined-target",
  before = "linking/find-default-target",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-target" },
    },
  },
  execute = function (event)
    local source, om, si, si_props, si_flags, target =
        lutils:unwrap_select_target_event (event)

    -- An explicitly defined target always wins.
    if target then
      return
    end

    if not EQ_PLAYBACK_NODE_NAMES [si_props ["node.name"]] then
      return
    end

    local target_direction = cutils.getTargetDirection (si_props)

    -- Returns can_passthrough on success, nil if the candidate is unusable.
    local function check (candidate)
      local props = candidate.properties
      if is_virtual (props) then
        return nil
      end
      if not lutils.canLink (si_props, candidate) then
        return nil
      end
      local compatible, can_passthrough =
          lutils.checkPassthroughCompatibility (si, candidate)
      if not compatible then
        return nil
      end
      return can_passthrough
    end

    local picked, picked_can_passthrough, picked_reason = nil, false, nil

    -- 1. The default sink, if it is a real device.
    local default_target = lutils.findDefaultLinkable (si)
    if default_target then
      local can_passthrough = check (default_target)
      if can_passthrough ~= nil then
        picked = default_target
        picked_can_passthrough = can_passthrough
        picked_reason = "default"
      end
    end

    local function consider (candidate, reason)
      local can_passthrough = check (candidate)
      if can_passthrough ~= nil then
        picked = candidate
        picked_can_passthrough = can_passthrough
        picked_reason = reason
        return true
      end
      return false
    end

    -- 2. Bluetooth output, if any.
    if not picked then
      local best, best_priority = nil, -1
      for candidate in om:iterate {
        type = "SiLinkable",
        Constraint { "media.type", "=", si_props ["media.type"] },
        Constraint { "item.node.direction", "=", target_direction },
      } do
        local props = candidate.properties
        local name = tostring (props ["node.name"] or "")
        local priority = tonumber (props ["priority.session"]) or 0
        if name:match ("^bluez_output%.") and priority > best_priority and
            check (candidate) ~= nil then
          best = candidate
          best_priority = priority
        end
      end
      if best then
        consider (best, "bluetooth")
      end
    end

    -- 3. The built-in analog sink.
    if not picked then
      local analog = om:lookup {
        type = "SiLinkable",
        Constraint { "node.name", "=", ANALOG_SINK_NAME },
      }
      if analog then
        consider (analog, "analog")
      end
    end

    -- 4. Any other real output.
    if not picked then
      local best, best_priority = nil, -1
      for candidate in om:iterate {
        type = "SiLinkable",
        Constraint { "media.type", "=", si_props ["media.type"] },
        Constraint { "item.node.direction", "=", target_direction },
      } do
        local props = candidate.properties
        local priority = tonumber (props ["priority.session"]) or 0
        if priority > best_priority and check (candidate) ~= nil then
          best = candidate
          best_priority = priority
        end
      end
      if best then
        consider (best, "fallback")
      end
    end

    if picked then
      log:info (si, string.format (
          "... eq-output device target picked (%s): %s (%s), can_passthrough:%s",
          picked_reason,
          tostring (picked.properties ["node.name"]),
          tostring (picked.properties ["node.id"]),
          tostring (picked_can_passthrough)))
      si_flags.can_passthrough = picked_can_passthrough
      event:set_data ("target", picked)
    else
      log:info (si, "... no device target available for eq-output, leaving it to the policy")
    end
  end
}:register ()
