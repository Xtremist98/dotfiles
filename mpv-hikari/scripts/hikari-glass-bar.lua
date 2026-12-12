-- hikari-glass-bar: a light, uosc-compatible "modern" bottom bar.
-- Draws a translucent panel and an Android-style wavy seek bar with a knob.
-- It is decoration only: uosc keeps all seeking, menus and controls.
-- No blur, no shader, no external dependency. Updates at most 10 times/second
-- and only while the bar is visible.

local msg = require('mp.msg')
local options = require('mp.options')

local opts = {
    hover_distance = 140, -- px from the bottom of the window
    panel_alpha = 0.42,   -- 0 = invisible, 1 = solid
    wave_alpha = 0.55,
    wave_height = 26,
    knob_radius = 5,
}
options.read_options(opts, 'hikari_glass_bar')

local overlay = mp.create_osd_overlay('ass-events')
overlay.z = -5 -- under uosc (z 0), above the video

local state = {w = 0, h = 0, time = 0, duration = 0, visible = false, dirty = true}

-- Colours: follow the active hikari palette when it writes uosc-color.
local color = {foreground = 'a7c080', heatmap = 'e69875', match = '7fbbb3',
               curtain = '100d08', background = '1a1713', foreground_text = '1a1713'}

local function bgr(hex)
    if type(hex) ~= 'string' or #hex ~= 6 then return 'FFFFFF' end
    return (hex:sub(5, 6) .. hex:sub(3, 4) .. hex:sub(1, 2)):upper()
end

local function alpha(a)
    local v = math.max(0, math.min(1, a))
    return string.format('%02X', math.floor((1 - v) * 255 + 0.5))
end

local function read_palette()
    local raw = mp.get_property_native('script-opts')
    local str
    if type(raw) == 'table' then
        str = raw['uosc-color']
    elseif type(raw) == 'string' then
        str = raw:match('uosc%-color=([^,]+)')
    end
    if type(str) ~= 'string' then return end
    for pair in str:gmatch('[^,]+') do
        local key, value = pair:match('^%s*([%w_]+)%s*=%s*(%x%x%x%x%x%x)%s*$')
        if key and value and color[key] then color[key] = value end
    end
end

local function rounded_rect(x1, y1, x2, y2, r)
    r = math.max(0, math.min(r, (x2 - x1) / 2, (y2 - y1) / 2))
    return string.format(
        'm %d %d l %d %d b %d %d %d %d l %d %d b %d %d %d %d l %d %d b %d %d %d %d l %d %d b %d %d %d %d',
        x1 + r, y1, x2 - r, y1, x2, y1, x2, y1 + r,
        x2, y2 - r, x2, y2, x2 - r, y2,
        x1 + r, y2, x1, y2, x1, y2 - r,
        x1, y1 + r, x1, y1, x1 + r, y1)
end

-- One soft hump, drawn as a polygon. Centred at cx, width w, height h.
local function hump(cx, width, height, base)
    local steps, pts = 12, {}
    for i = 0, steps do
        local t = i / steps
        local x = cx - width / 2 + width * t
        local y = base - height * math.sin(math.pi * t) ^ 2
        pts[#pts + 1] = string.format('l %d %d', math.floor(x + 0.5), math.floor(y + 0.5))
    end
    for i = steps, 0, -1 do
        local t = i / steps
        local x = cx - width / 2 + width * t
        pts[#pts + 1] = string.format('l %d %d', math.floor(x + 0.5), base)
    end
    return 'm ' .. table.concat(pts, ' ')
end

local function render()
    local w, h = state.w, state.h
    if w <= 0 or h <= 0 then return end

    local lines = {}
    local panel_top = h - 108
    local panel_bottom = h - 3
    local panel_left, panel_right = 26, w - 26

    -- Translucent panel, no blur.
    lines[#lines + 1] = string.format('{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H%s&\\p1}%s{\\p0}',
        bgr(color.background), alpha(opts.panel_alpha),
        rounded_rect(panel_left, panel_top, panel_right, panel_bottom, 12))

    -- Android-style humps above the timeline.
    local base = h - 17
    local wave_top = base - opts.wave_height
    local palette = {color.foreground, color.match, color.heatmap}
    local count = 9
    for i = 0, count - 1 do
        local cx = panel_left + (panel_right - panel_left) * (i + 0.5) / count
        lines[#lines + 1] = string.format('{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H%s&\\p1}%s{\\p0}',
            bgr(palette[(i % 3) + 1]), alpha(opts.wave_alpha),
            hump(cx, (panel_right - panel_left) / count * 1.25, opts.wave_height * (0.45 + (i % 3) * 0.2), base))
    end

    -- Thin progress line, played part brighter.
    local dur = state.duration
    local frac = (type(dur) == 'number' and dur > 0) and math.max(0, math.min(1, state.time / dur)) or 0
    local x0, x1 = panel_left + 8, panel_right - 8
    local line_y = h - 10
    lines[#lines + 1] = string.format('{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H64&\\p1}m %d %d l %d %d l %d %d l %d %d{\\p0}',
        bgr(color.foreground_text), x0, line_y - 1, x1, line_y - 1, x1, line_y, x0, line_y)
    local px = math.floor(x0 + (x1 - x0) * frac + 0.5)
    lines[#lines + 1] = string.format('{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H28&\\p1}m %d %d l %d %d l %d %d l %d %d{\\p0}',
        bgr(color.foreground), x0, line_y - 2, px, line_y - 2, px, line_y + 1, x0, line_y + 1)

    -- Knob.
    local r = opts.knob_radius
    local cy = line_y - 1
    lines[#lines + 1] = string.format('{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H00&\\p1}' ..
        'm %d %d b %d %d %d %d %d %d b %d %d %d %d %d %d{\\p0}',
        bgr(color.foreground_text),
        px - r, cy, px - r, cy - r, px + r, cy - r, px + r, cy,
        px + r, cy + r, px - r, cy + r, px - r, cy)

    overlay.data = table.concat(lines, '\n')
    overlay:update()
    state.dirty = false
end

local function hide()
    if not state.drawn then return end
    overlay:remove()
    state.drawn = nil
end

local function tick()
    if not state.visible then hide(); return end
    if not state.dirty then return end
    state.drawn = true
    render()
end

mp.register_event('file-loaded', function()
    read_palette()
    state.time = mp.get_property_number('time-pos') or 0
    state.duration = mp.get_property_number('duration') or 0
    state.dirty = true
end)

mp.observe_property('osd-dimensions', 'native', function(_, v)
    if type(v) ~= 'table' then return end
    state.w, state.h = tonumber(v.w) or 0, tonumber(v.h) or 0
    state.dirty = true
end)

mp.observe_property('playback-time', 'number', function(_, v)
    if v then state.time = v; state.dirty = true end
end)

mp.observe_property('duration', 'number', function(_, v)
    state.duration = v or 0
    state.dirty = true
end)

mp.observe_property('mouse-pos', 'native', function(_, v)
    local visible = false
    if type(v) == 'table' and v.hover ~= false and state.h > 0 then
        visible = tonumber(v.y) >= state.h - opts.hover_distance
    end
    if visible ~= state.visible then
        state.visible = visible
        state.dirty = true
        if not visible then hide() end
    end
end)

mp.add_periodic_timer(0.1, tick)
read_palette()
