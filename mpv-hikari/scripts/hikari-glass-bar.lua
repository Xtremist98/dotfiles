-- hikari-glass-bar: a light, custom, snad-style bottom bar for hikari mpv.
-- Draws its own seek bar (with Android-style wave) and icon row, handles
-- clicks, and leaves uosc's menus and every hikari script intact.
-- No blur, no shader, no external dependency. Redraws only while visible,
-- at most 10 times/second.

local msg = require('mp.msg')
local utils = require('mp.utils')
local options = require('mp.options')

local opts = {
    panel_alpha = 0.46,
    wave_alpha = 0.55,
    show_distance = 150, -- px from the bottom where the bar appears
}
options.read_options(opts, 'hikari_glass_bar')

local overlay = mp.create_osd_overlay('ass-events')
-- Keep it at the normal OSD level: negative z can be drawn behind the video.
overlay.z = 0

local state = {
    w = 0, h = 0, time = 0, duration = 0, pause = false, idle = true,
    visible = false, drawn = false, dirty = true, pressed = false, forced = false, show_until = 0,
    title = '', info = {},
    hit = {},
}

local color = {foreground = 'a7c080', foreground_text = '1a1713',
               background = '1a1713', background_text = 'd1c4a9',
               curtain = '100d08', match = '7fbbb3', heatmap = 'e69875'}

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
    if type(raw) == 'table' then str = raw['uosc-color']
    elseif type(raw) == 'string' then str = raw:match('uosc%-color=([^,]+)') end
    if type(str) ~= 'string' then return end
    for pair in str:gmatch('[^,]+') do
        local key, value = pair:match('^%s*([%w_]+)%s*=%s*(%x%x%x%x%x%x)%s*$')
        if key and value and color[key] then color[key] = value end
    end
end

local function n(v) return math.floor(v + 0.5) end

local function rounded_rect(x1, y1, x2, y2, r)
    r = math.max(0, math.min(r, (x2 - x1) / 2, (y2 - y1) / 2))
    local k = r * 0.5523
    return string.format(
        'm %d %d l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d '
        .. 'l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d',
        n(x1 + r), n(y1), n(x2 - r), n(y1),
        n(x2 - r + k), n(y1), n(x2), n(y1 + r - k), n(x2), n(y1 + r),
        n(x2), n(y2 - r), n(x2), n(y2 - r + k), n(x2 - r + k), n(y2), n(x2 - r), n(y2),
        n(x1 + r), n(y2), n(x1 + r - k), n(y2), n(x1), n(y2 - r + k), n(x1), n(y2 - r),
        n(x1), n(y1 + r), n(x1), n(y1 + r - k), n(x1 + r - k), n(y1), n(x1 + r), n(y1))
end

local function hump(cx, width, height, base)
    local steps, pts = 12, {}
    pts[#pts + 1] = string.format('m %d %d', n(cx - width / 2), n(base))
    for i = 0, steps do
        local t = i / steps
        pts[#pts + 1] = string.format('l %d %d',
            n(cx - width / 2 + width * t), n(base - height * math.sin(math.pi * t) ^ 2))
    end
    for i = steps, 0, -1 do
        local t = i / steps
        pts[#pts + 1] = string.format('l %d %d', n(cx - width / 2 + width * t), n(base))
    end
    return table.concat(pts, ' ')
end

local function clock(t)
    if type(t) ~= 'number' or t < 0 or t ~= t then return '0:00' end
    local s = math.floor(t)
    return string.format('%d:%02d', math.floor(s / 60), s % 60)
end

local function short_codec(value)
    local v = tostring(value or ''):lower()
    if v:find('h264') or v:find('avc') then return 'AVC1' end
    if v:find('hevc') or v:find('h265') then return 'HEVC' end
    if v:find('av01') or v:find('av1') then return 'AV1' end
    if v:find('vp9') then return 'VP9' end
    if v:find('aac') then return 'AAC' end
    if v:find('opus') then return 'OPUS' end
    if v:find('ac3') then return 'AC3' end
    if v:find('dts') then return 'DTS' end
    if v:find('flac') then return 'FLAC' end
    return v:upper():sub(1, 6)
end

local CH_LABEL = {[1] = '1.0', [2] = '2.0', [3] = '3.0', [4] = '4.0',
                  [6] = '5.1', [7] = '6.1', [8] = '7.1'}
local LAYOUT_LABEL = {mono = '1.0', stereo = '2.0', ['2.0'] = '2.0', ['3.0'] = '3.0',
                      quad = '4.0', ['4.0'] = '4.0', ['5.0'] = '5.0', ['5.1'] = '5.1',
                      ['6.1'] = '6.1', ['7.1'] = '7.1'}

local function audio_layout()
    local params = mp.get_property_native('audio-params')
    local layout = type(params) == 'table' and tostring(params.channels or ''):lower() or ''
    if LAYOUT_LABEL[layout] then return LAYOUT_LABEL[layout] end
    local n = type(params) == 'table' and tonumber(params['channel-count']) or nil
    if type(n) == 'number' and n > 0 then
        local k = math.floor(n + 0.5)
        return CH_LABEL[k] or (k .. '.0')
    end
    local codec = tostring(mp.get_property('audio-codec') or ''):lower()
    for _, v in ipairs({'7.1', '6.1', '5.1', '5.0', '4.0', '3.0', '2.0', '1.0'}) do
        if codec:find(v, 1, true) then return v end
    end
    if codec:find('stereo', 1, true) then return '2.0' end
    if codec:find('mono', 1, true) then return '1.0' end
    return nil
end

local function read_file_info()
    state.title = mp.get_property('media-title') or mp.get_property('filename') or ''
    local info = {}
    -- Requested order: video codec, resolution, fps, audio codec, channels.
    local vc = short_codec(mp.get_property('video-codec'))
    if vc ~= '' then info[#info + 1] = vc end
    local h = mp.get_property_number('video-params/h')
    if type(h) == 'number' and h > 0 then info[#info + 1] = math.floor(h + 0.5) .. 'p' end
    local fps = mp.get_property_number('container-fps') or mp.get_property_number('estimated-vf-fps')
    if type(fps) == 'number' and fps > 0 then info[#info + 1] = string.format('%.0f fps', fps) end
    local ac = short_codec(mp.get_property('audio-codec-name') or mp.get_property('audio-codec'))
    if ac ~= '' then info[#info + 1] = ac end
    local layout = audio_layout()
    if layout then info[#info + 1] = 'Audio ' .. layout end
    state.info = info
end

local function bar_scale(h, w)
    if not h or h <= 0 then return 1 end
    -- Gentle growth: fullscreen stays close to the tuned 720p size instead
    -- of scaling linearly (which felt oversized on a 1080p screen).
    local s = math.max(0.75, math.min(2.0, (h / 720) ^ 0.3))
    -- Narrow (tiled) windows shrink the bar too, so the time never collides
    -- with the left icon row.
    if w and w > 0 then s = s * math.min(1, w / 1280) end
    return s
end

local ui_scale = 1

local function txt(x, y, size, text, hex, align, bold)
    return string.format('{\\rDefault\\an%d\\pos(%d,%d)\\fnNoto Sans\\fs%d\\b%d\\bord%.1f\\shad0\\3c&H%s&\\3a&H%s&\\1c&H%s&}%s',
        align or 5, n(x), n(y), n(size), bold and 1 or 0, 1.2 * ui_scale,
        bgr(color.background), alpha(0.45), bgr(hex), text)
end

local function icon(x, y, size, name, hex, align)
    return string.format('{\\rDefault\\an%d\\pos(%d,%d)\\fnMaterialIconsRound-Regular\\fs%d\\bord%.1f\\shad0\\3c&H%s&\\3a&H%s&\\1c&H%s&}%s',
        align or 5, n(x), n(y), n(size), 1 * ui_scale,
        bgr(color.background), alpha(0.45), bgr(hex), name)
end

local function circle(cx, cy, r, hex, a)
    local k = r * 0.5523
    return string.format('{\\rDefault\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H%s&\\p1}'
        .. 'm %d %d b %d %d %d %d %d %d b %d %d %d %d %d %d '
        .. 'b %d %d %d %d %d %d b %d %d %d %d %d %d{\\p0}',
        bgr(hex), alpha(a or 1),
        n(cx - r), n(cy), n(cx - r), n(cy - k), n(cx - k), n(cy - r), n(cx), n(cy - r),
        n(cx + k), n(cy - r), n(cx + r), n(cy - k), n(cx + r), n(cy),
        n(cx + r), n(cy + k), n(cx + k), n(cy + r), n(cx), n(cy + r),
        n(cx - k), n(cy + r), n(cx - r), n(cy + k), n(cx - r), n(cy))
end

local function render()
    local w, h = state.w, state.h
    if w <= 0 or h <= 0 then return end
    local lines, hit = {}, {}
    state.hit = hit

    -- Scale the whole bar with the window so fullscreen keeps the same
    -- proportions as the 720p layout.
    local S = bar_scale(h, w)
    ui_scale = S

    local px1, px2 = n(20 * S), n(w - 20 * S)
    -- Panel grows upward; the content row stays at its original height.
    local py1, py2 = n(h - 192 * S), n(h - 8 * S)
    local content_top = h - 128 * S
    state.panel = {x1 = px1, x2 = px2, y1 = py1, y2 = py2}
    -- One uniform, very clear glass panel: no blur and no bands.
    lines[#lines + 1] = string.format('{\\rDefault\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H%s&\\p1}%s{\\p0}',
        bgr(color.background), alpha(opts.panel_alpha), rounded_rect(px1, py1, px2, py2, 12 * S))

    -- One left edge for everything: title, seek bar and play button.
    -- One right edge: seek bar end and pills end.
    local left = px1 + 41 * S       -- play_x (px1+64*S) - circle radius (23*S)
    local right_edge = px2 - 41 * S
    local title_row_y = (py1 + content_top + 36 * S) / 2 -- centre of the empty space

    -- Capsule quality pills on the right, same row as the title.
    local pill_h, pill_gap = 22 * S, 8 * S
    local pill_y = title_row_y - pill_h / 2
    local pills_left = right_edge
    for i = #state.info, 1, -1 do
        local label = state.info[i]
        local pw = (#label * 9 + 24) * S
        lines[#lines + 1] = string.format(
            '{\\rDefault\\an7\\pos(0,0)\\bord%.1f\\shad0\\1c&H%s&\\1a&H%s&\\3c&H%s&\\3a&H%s&\\p1}%s{\\p0}',
            1.2 * S, bgr(color.background), alpha(0.55), bgr(color.foreground), alpha(0.4),
            rounded_rect(pills_left - pw, pill_y, pills_left, pill_y + pill_h, pill_h / 2))
        lines[#lines + 1] = txt(pills_left - pw / 2, title_row_y, 14 * S, label, color.foreground, 5)
        pills_left = pills_left - pw - pill_gap
    end

    -- Bold file name on the left, with a playlist counter like the reference.
    if state.title ~= '' then
        local title = state.title
        local count = mp.get_property_number('playlist-count') or 1
        local pos = mp.get_property_number('playlist-pos-1')
        if count > 1 and type(pos) == 'number' then
            title = string.format('[%02d/%02d] %s',
                math.floor(pos + 0.5), math.floor(count + 0.5), title)
        end
        local max_chars = math.max(8, math.floor((pills_left - left - 18 * S) / (14 * S)))
        if #title > max_chars then title = title:sub(1, max_chars - 1) .. '…' end
        lines[#lines + 1] = txt(left, title_row_y, 32 * S, title, color.foreground, 4, true)
    end

    -- Seek bar: spans from the title's left edge to the pills' right edge.
    local sx1, sx2 = left, right_edge
    local sy = content_top + 36 * S
    local ty1, ty2 = sy - 1 * S, sy + 2 * S
    lines[#lines + 1] = string.format('{\\rDefault\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H%s&\\p1}m %d %d l %d %d l %d %d l %d %d{\\p0}',
        bgr(color.foreground), alpha(0.45), sx1, n(ty1), sx2, n(ty1), sx2, n(ty2), sx1, n(ty2))
    local dur = state.duration
    local frac = (type(dur) == 'number' and dur > 0) and math.max(0, math.min(1, state.time / dur)) or 0
    local kx = n(sx1 + (sx2 - sx1) * frac)
    lines[#lines + 1] = string.format('{\\rDefault\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H%s&\\p1}m %d %d l %d %d l %d %d l %d %d{\\p0}',
        bgr(color.foreground), alpha(0.95), sx1, n(ty1), kx, n(ty1), kx, n(ty2), sx1, n(ty2))
    lines[#lines + 1] = circle(kx, sy, 7 * S, color.foreground, 1)
    lines[#lines + 1] = circle(kx, sy, 4 * S, color.background_text, 1)
    hit.seek = {x1 = sx1, x2 = sx2, y1 = sy - 16 * S, y2 = sy + 16 * S}

    -- Big play/pause circle on the left.
    local cy = py2 - 37 * S
    local play_x = px1 + 64 * S
    lines[#lines + 1] = circle(play_x, cy, 23 * S, color.foreground, 1)
    lines[#lines + 1] = icon(play_x, cy, 24 * S,
        (state.pause or state.idle) and 'play_arrow' or 'pause', color.background, 5)
    hit.play = {x1 = play_x - 25 * S, x2 = play_x + 25 * S, y1 = cy - 25 * S, y2 = cy + 25 * S}

    -- Left controls.
    local left = {
        {'prev', 'arrow_back_ios', 'script-binding uosc/prev'},
        {'replay10', 'replay_10', 'seek -10 exact'},
        {'forward10', 'forward_10', 'seek 10 exact'},
        {'next', 'arrow_forward_ios', 'script-binding uosc/next'},
        {'volume', 'volume_up', 'cycle mute'},
    }
    local x = play_x + 58 * S
    for _, item in ipairs(left) do
        lines[#lines + 1] = icon(x, cy, 21 * S, item[2], color.foreground, 5)
        hit[item[1]] = {x1 = x - 16 * S, x2 = x + 16 * S, y1 = cy - 18 * S, y2 = cy + 18 * S, cmd = item[3]}
        x = x + 42 * S
    end

    -- Right controls and time.
    local right = {
        {'settings', 'settings', 'script-binding uosc/menu'},
        {'loop', 'repeat', 'cycle loop-file'},
        {'playlist', 'list_alt', 'script-binding uosc/items'},
        {'hikari_resume', 'history', 'script-binding hikari_resume/open-menu'},
        {'hikari_skip', 'fast_forward', 'script-binding hikari_skip/open-menu'},
        {'hikari_speed', 'speed', 'script-binding hikari_speed/open-menu'},
        {'hikari_subs', 'text_fields', 'script-binding hikari_subs/open-menu'},
        {'subtitles', 'subtitles', 'script-binding uosc/subtitles'},
        {'audio', 'audiotrack', 'script-binding uosc/audio'},
        {'hikari_palettes', 'palette', 'script-binding hikari_palettes/open-menu'},
        {'hikari_language', 'language', 'script-binding hikari_language/open-menu'},
        {'fullscreen', 'crop_free', 'cycle fullscreen'},
    }
    local rx = px2 - 49 * S -- keeps the fullscreen glyph flush with the seek bar end
    for i = #right, 1, -1 do
        local item = right[i]
        lines[#lines + 1] = icon(rx, cy, 21 * S, item[2], color.foreground, 5)
        hit[item[1]] = {x1 = rx - 16 * S, x2 = rx + 16 * S, y1 = cy - 18 * S, y2 = cy + 18 * S, cmd = item[3]}
        rx = rx - 42 * S
    end
    lines[#lines + 1] = txt(rx - 16 * S, cy, 17 * S,
        string.format('%s / %s', clock(state.time), clock(state.duration)), color.foreground, 6)

    local data = table.concat(lines, '\n')
    if data == state.last_data then
        state.drawn, state.dirty = true, false
        return
    end
    state.last_data = data
    overlay.res_x, overlay.res_y = w, h
    overlay.data = data
    overlay:update()
    state.drawn, state.dirty = true, false
end

local function inside(box, m)
    return box and type(m) == 'table' and m.hover ~= false
        and m.x >= box.x1 and m.x <= box.x2 and m.y >= box.y1 and m.y <= box.y2
end

local function on_click()
    local m = mp.get_property_native('mouse-pos')
    if inside(state.hit.seek, m) then
        local box = state.hit.seek
        local frac = (m.x - box.x1) / (box.x2 - box.x1)
        frac = math.max(0, math.min(1, frac))
        if type(state.duration) == 'number' and state.duration > 0 then
            mp.commandv('seek', string.format('%.3f', frac * state.duration), 'absolute+exact')
        end
        return
    end
    for _, box in pairs(state.hit) do
        if box.cmd and inside(box, m) then mp.command(box.cmd); return end
    end
    if inside(state.hit.play, m) then mp.command('cycle pause') end
end

-- Forced bindings beat uosc's own mbtn_left section. They exist only while
-- the pointer is on our panel, so clicks elsewhere keep their normal meaning.
local bound = false
local function mouse_section(enable)
    if enable == bound then return end
    if enable then
        mp.add_forced_key_binding('MBTN_LEFT', 'glass_click', on_click)
        mp.add_forced_key_binding('MBTN_LEFT_DBL', 'glass_dbl', function() end)
    else
        mp.remove_key_binding('glass_click')
        mp.remove_key_binding('glass_dbl')
    end
    bound = enable
end

local function hide()
    if state.drawn then overlay:remove(); state.drawn = false; state.last_data = nil end
end

-- One visibility rule for both the timer and mouse-pos observer. Having the
-- observer decide on cursor position alone made the bar hide on every mouse
-- move during the post-load show window (and while paused), while tick() put
-- it straight back: the bar blinked on the first hovers after every new file.
local function update_visibility(m)
    local scale = bar_scale(state.h, state.w)
    local visible = state.forced or state.pause or mp.get_time() < state.show_until
        or (type(m) == 'table' and m.hover ~= false and state.h > 0
        and tonumber(m.y) >= state.h - opts.show_distance * scale)
    if visible ~= state.visible then
        state.visible = visible
        state.dirty = true
        if not visible then hide() end
    end
end

-- Keep subtitles clear of the panel while it is visible. Text subtitles use
-- sub-margin-y-offset; ASS and bitmap subtitles ignore that option, so they
-- are moved with sub-pos instead. sub-margin-y itself is never changed.
local sub_offset = 0
local sub_pos_set = nil
local base_sub_pos = mp.get_property_number('sub-pos') or 100
local has_sub_offset = mp.get_property_native('sub-margin-y-offset') ~= nil

local function set_sub_pos(value)
    value = math.max(0, math.min(100, value))
    -- Always compare against the real property, not just the last value we
    -- wrote: hikari-subs may re-apply the user's height after we lift.
    local current = mp.get_property_number('sub-pos') or 100
    if math.abs(current - value) < 0.01 then sub_pos_set = value; return end
    sub_pos_set = value
    mp.set_property_number('sub-pos', value)
end

-- hikari-subs' height menu writes sub-pos; remember that as the user's base so
-- the panel can restore it instead of forcing 100 when it hides.
mp.observe_property('sub-pos', 'number', function(_, v)
    if type(v) ~= 'number' then return end
    if sub_pos_set and math.abs(v - sub_pos_set) < 0.01 then return end
    base_sub_pos = v
end)

local function current_sub_codec()
    return tostring(mp.get_property('current-tracks/sub/codec') or ''):lower()
end

-- Displayed video height in window pixels (black bars excluded).
local function video_display_height()
    local vp = mp.get_property_native('video-params')
    if type(vp) ~= 'table' then return nil end
    local aspect = tonumber(vp.aspect) or tonumber(vp.dar)
    if not aspect or aspect <= 0 then
        local dw, dh = tonumber(vp.dw), tonumber(vp.dh)
        if dw and dh and dh > 0 then aspect = dw / dh end
    end
    if not aspect or aspect <= 0 then
        local vw, vh = tonumber(vp.w), tonumber(vp.h)
        if vw and vh and vh > 0 then aspect = vw / vh end
    end
    if not aspect or aspect <= 0 or state.w <= 0 or state.h <= 0 then return nil end
    if state.w / state.h > aspect then return state.h end
    return state.w / aspect
end

local function update_subtitle_position()
    local codec = current_sub_codec()
    local ass = codec == 'ass' or codec == 'ssa'
    local bitmap = codec:find('pgs', 1, true) or codec:find('dvd', 1, true)
        or codec:find('dvb', 1, true) or codec:find('xsub', 1, true)
    local offset_want = 0
    local pos_want = base_sub_pos

    if state.visible and state.h > 0 then
        local S = bar_scale(state.h, state.w)
        local gap = math.max(10, 18 * S)
        -- ASS/bitmap margins are estimates, so leave them a little more room
        -- than plain text (whose offset is exact).
        local styled_gap = math.max(14, 24 * S)

        if ass then
            -- ASS dialogue is laid out against the window bottom, but its
            -- margin uses the video height (sub-ass-force-margins + sub-scale).
            -- sub-margin-y-offset does nothing here; only sub-pos moves it.
            local vh = video_display_height() or state.h
            local scale = mp.get_property_number('sub-scale') or 1
            if mp.get_property_native('sub-scale-by-window') ~= false then
                scale = scale * (vh / 720)
            end
            local margin = (mp.get_property_number('sub-margin-y') or 0) * scale
            -- Glyph boxes sit a couple of pixels above the margin line.
            margin = margin + 2
            local base_bottom = state.h - margin - (100 - base_sub_pos) * 0.01 * state.h
            local target = state.h - 192 * S - styled_gap
            if base_bottom > target then
                -- sub-pos moves ASS by about 0.98% of the window height per unit.
                pos_want = base_sub_pos - (base_bottom - target) / (0.0098 * state.h)
                pos_want = math.max(0, math.min(base_sub_pos, pos_want))
            end
        elseif bitmap then
            -- Bitmap subtitles live inside the video frame and keep the disc's
            -- bottom margin (roughly 12% of the frame). sub-pos moves them by
            -- about 1% of the video height per unit. Signs share the shift, but
            -- this only engages when the frame bottom is behind the panel.
            local vh = video_display_height()
            if vh and vh > 0 then
                local video_bottom = (state.h + vh) / 2
                -- DVDs keep their own margin; PGS usually hugs the bottom of
                -- the visible image, which sits higher in letterboxed films.
                local base_margin = (codec:find('dvd', 1, true) and 0.115 or 0.13) * vh
                local base_bottom = video_bottom - base_margin
                    - (100 - base_sub_pos) * 0.01 * vh
                local target = state.h - 192 * S - styled_gap
                if base_bottom > target then
                    pos_want = base_sub_pos - (base_bottom - target) / (0.01 * vh)
                    pos_want = math.max(0, math.min(base_sub_pos, pos_want))
                end
            end
        elseif has_sub_offset then
            -- Plain text: sub-pos already raises it when the height menu is not
            -- "normal", so account for that before adding the offset.
            local scale = mp.get_property_number('sub-scale') or 1
            if mp.get_property_native('sub-scale-by-window') ~= false then
                scale = scale * (state.h / 720)
            end
            if scale > 0 then
                local base = mp.get_property_number('sub-margin-y') or 0
                local raised = (100 - base_sub_pos) * 0.01 * state.h
                offset_want = math.max(0,
                    math.ceil((192 * S + gap - raised) / scale - base))
            end
        end
    end

    if offset_want ~= sub_offset then
        mp.set_property_number('sub-margin-y-offset', offset_want)
        sub_offset = offset_want
    end
    if math.abs(pos_want - (mp.get_property_number('sub-pos') or base_sub_pos)) > 0.01 then
        set_sub_pos(pos_want)
    elseif pos_want == base_sub_pos then
        sub_pos_set = base_sub_pos
    end
end

local function tick()
    -- Recompute visibility here as well: mouse-pos observers only fire on
    -- movement, so a pointer already resting at the bottom would be missed.
    local m = mp.get_property_native('mouse-pos')
    update_visibility(m)
    update_subtitle_position()
    if not state.visible then mouse_section(false); return end
    if state.dirty then render() end
    local menu_open = mp.get_property_native('user-data/uosc/menu/type') ~= nil
    mouse_section(not menu_open and inside(state.panel, m))
end

local function disable_uosc_elements()
    -- Replace uosc's visible timeline/controls; its menus stay available.
    mp.commandv('script-message-to', 'uosc', 'disable-elements', 'hikari_glass_bar',
        'timeline,controls,volume,speed')
end

-- uosc may still be loading when this script starts, and the idle screen never
-- fires `file-loaded`: wait until every script is loaded, then disable its bar
-- again. uosc-user.conf does the same from uosc's own startup options.
mp.add_timeout(0.1, disable_uosc_elements)
mp.add_timeout(0.6, disable_uosc_elements)

mp.register_event('file-loaded', function()
    read_palette()
    read_file_info()
    state.time = mp.get_property_number('time-pos') or 0
    state.duration = mp.get_property_number('duration') or 0
    state.pause = mp.get_property_native('pause') == true
    state.idle = false
    state.show_until = mp.get_time() + 2 -- show briefly so the bar is discoverable
    state.dirty = true
    disable_uosc_elements()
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

-- Tracks can be detected after file-loaded; refresh the info pills then.
local function refresh_info(_, v)
    if v == nil then return end
    read_file_info()
    state.dirty = true
end
mp.observe_property('audio-params', 'native', refresh_info)
mp.observe_property('video-params', 'native', refresh_info)

mp.observe_property('pause', 'bool', function(_, v)
    state.pause = v == true
    state.dirty = true
end)

mp.observe_property('idle-active', 'bool', function(_, v)
    state.idle = v == true
    state.dirty = true
end)

mp.observe_property('mouse-pos', 'native', function(_, v)
    update_visibility(v)
end)

-- Hikari menu, reachable from the settings button with Alt+S etc. as before.
-- Useful for testing: `script-message hikari_glass_bar/show` forces the bar up.
mp.register_script_message('show', function()
    local d = mp.get_property_native('osd-dimensions')
    if type(d) == 'table' then state.w, state.h = tonumber(d.w) or 0, tonumber(d.h) or 0 end
    state.forced, state.visible, state.dirty = true, true, true
    tick()
end)

mp.add_periodic_timer(0.1, tick)
read_palette()
