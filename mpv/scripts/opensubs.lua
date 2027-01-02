-- opensubs.lua — unlimited subtitles for mpv (uosc or mpv-youtube-layout)
--
-- Uses the legacy OpenSubtitles REST API (rest.opensubtitles.org), which does
-- not have the 5-downloads-per-day limit of the newer opensubtitles.com API.
-- Subtitles are fetched through the Stremio OpenSubtitles v3 UTF-8 endpoint
-- when possible, with the legacy download link as a fallback.
--
-- Keys:
--   b                       open the subtitle menu (configurable)
--   uosc subtitle menu      "Search online" opens this menu as well
--   mpv-youtube-layout      Subtitles/CC → Search online subtitles
--
-- Config: ~/.config/mpv/script-opts/opensubs.conf
--
--   languages=eng           comma separated OpenSubtitles languages
--   auto=hash               off | hash   (hash = only exact file matches)
--   hi=include              include | exclude | only
--   key=b                   key that opens the menu (empty disables it)
--   menu_limit=40           max results shown
--   cache_dir=~~/cache/opensubs
--   timeout=15              network timeout in seconds
--   min_duration=900        do not auto-download for shorter videos
--   debug=no                verbose logging
--
-- Downloaded subtitles are saved next to the video as
-- "<video name>.<ext>" (for example "E08 - Too Far Gone.srt").  With several
-- configured languages the language code is inserted: "E08 - Too Far Gone.en.srt".
-- mpv then loads them automatically.  Streams and read-only folders fall back
-- to the cache.

local mp = require('mp')
local msg = require('mp.msg')
local utils = require('mp.utils')
local options = require('mp.options')

local SCRIPT = mp.get_script_name() or 'opensubs'
local API = 'https://rest.opensubtitles.org'
local STREMIO_DOWNLOAD = 'https://subs5.strem.io/en/download/subencoding-stremio-utf8/src-api/file/'
local USER_AGENT = 'VLSub 0.10.3'
local MENU_TYPE = 'opensubs-results'
local STATUS_TYPE = 'opensubs-status'

local opts = {
  languages = 'eng',
  auto = 'hash',
  hi = 'include',
  key = 'b',
  menu_limit = 40,
  cache_dir = '~~/cache/opensubs',
  timeout = 15,
  min_duration = 900,
  debug = 'no',
}
options.read_options(opts, 'opensubs')

local function debug(...)
  if opts.debug == 'yes' then msg.verbose('[opensubs] ' .. table.concat({ ... }, ' ')) end
end

local function notify(text, duration)
  mp.osd_message(text, duration or 3)
end

-- ---------------------------------------------------------------------------
-- small helpers
-- ---------------------------------------------------------------------------

local function trim(s)
  return (tostring(s):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function url_encode(s)
  return (tostring(s):gsub('([^%w%-%._~])', function(c)
    return string.format('%%%02X', string.byte(c))
  end))
end

local function name_key(value)
  value = tostring(value or ''):lower():gsub('[^%w]+', ' ')
  return trim(value:gsub('%s+', ' '))
end

local function split_list(s)
  local out = {}
  for part in tostring(s):gmatch('[^,]+') do
    part = trim(part)
    if part ~= '' then out[#out + 1] = part:lower() end
  end
  return out
end

local LANGUAGES = split_list(opts.languages)
if #LANGUAGES == 0 then LANGUAGES = { 'eng' } end
local LANGUAGE_SET = {}
for _, lang in ipairs(LANGUAGES) do LANGUAGE_SET[lang] = true end

local function file_size(path)
  local file = io.open(path, 'rb')
  if not file then return nil end
  local size = file:seek('end')
  file:close()
  return size
end

local function read_head(path, bytes)
  local file = io.open(path, 'rb')
  if not file then return nil end
  local data = file:read(bytes or 4096) or ''
  file:close()
  return data
end

local function is_valid_subtitle(path)
  local size = file_size(path)
  if not size or size < 20 then return false end
  local head = read_head(path, 8192) or ''
  local lower = head:lower()
  if lower:find('<html', 1, true) or lower:find('<!doctype', 1, true) then return false end
  if lower:find('-->', 1, true) then return true end
  if lower:find('webvtt', 1, true) then return true end
  if lower:find('[script info]', 1, true) then return true end
  if head:find('^%s*%d+%s*[\r\n]') then return true end
  if head:find('^%s*%[') then return true end
  return false
end

local function fmt_count(n)
  n = tonumber(n) or 0
  if n >= 1000000 then return string.format('%.1fM', n / 1000000) end
  if n >= 1000 then return string.format('%.0fk', n / 1000) end
  return tostring(math.floor(n))
end

-- ---------------------------------------------------------------------------
-- filename parsing
-- ---------------------------------------------------------------------------

-- Tags that reliably mark the end of a release title.  Deliberately does not
-- include ambiguous words such as "web", "cam", "ts" or "dvd".
local STRONG_TAGS = {
  '480p', '576p', '720p', '1080p', '2160p', '4k', '8k', 'uhd',
  'bluray', 'blu-ray', 'brrip', 'bdrip', 'webrip', 'web-dl', 'webdl',
  'hdtv', 'hdcam', 'hdts', 'hdtc', 'hdrip', 'dvdrip', 'dvdscr', 'remux',
  'x264', 'x265', 'h264', 'h265', 'hevc', 'avc', 'xvid', 'divx', 'av1',
  '10bit', '8bit', 'hdr', 'hdr10', 'dolby', 'atmos', 'aac', 'ac3', 'eac3',
  'dts', 'ddp', 'truehd', 'flac', 'mp3', 'opus', 'proper', 'repack',
  'extended', 'remastered', 'imax', 'unrated', 'multi', 'dubbed', 'subbed',
  'esub',
}

local TECH_TOKEN = {}
for _, tag in ipairs(STRONG_TAGS) do
  for token in tag:gmatch('[%w]+') do TECH_TOKEN[token:lower()] = true end
end
for _, token in ipairs({ 'web', 'dl', 'rip', 'hd', 'dvd', 'cam', 'ts', 'tc', 'dd', 'bit' }) do
  TECH_TOKEN[token] = true
end

local JUNK_TOKEN = {
  new = true, proper = true, repack = true, extended = true, remastered = true,
  imax = true, unrated = true, complete = true, full = true, multi = true,
  dubbed = true, subbed = true, esub = true, web = true, dl = true, rip = true,
}

local function strip_ext(name)
  return (tostring(name):gsub('%.[A-Za-z0-9]+$', ''))
end

-- OpenSubtitles three-letter codes -> ISO 639-1 codes used in sidecar names.
local SHORT_LANGUAGE = {
  alb = 'sq', ara = 'ar', arm = 'hy', aze = 'az', baq = 'eu', bel = 'be',
  ben = 'bn', bos = 'bs', bul = 'bg', bur = 'my', cat = 'ca', chi = 'zh',
  cze = 'cs', dan = 'da', dut = 'nl', eng = 'en', est = 'et', eus = 'eu',
  fas = 'fa', fin = 'fi', fil = 'tl', fre = 'fr', fra = 'fr', geo = 'ka',
  ger = 'de', deu = 'de', glg = 'gl', gre = 'el', ell = 'el', heb = 'he',
  hin = 'hi', hrv = 'hr', hun = 'hu', ice = 'is', ind = 'id', ita = 'it',
  jpn = 'ja', kan = 'kn', kat = 'ka', kaz = 'kk', khm = 'km', kor = 'ko',
  lao = 'lo', lat = 'la', lav = 'lv', lit = 'lt', mac = 'mk', mal = 'ml',
  may = 'ms', mkd = 'mk', mne = 'me', msa = 'ms', mya = 'my', nep = 'ne',
  nld = 'nl', nob = 'no', nor = 'no', per = 'fa', pol = 'pl', por = 'pt',
  pob = 'pt', rum = 'ro', ron = 'ro', rus = 'ru', sin = 'si', slk = 'sk',
  slo = 'sk', slv = 'sl', som = 'so', spa = 'es', sqi = 'sq', srp = 'sr',
  swa = 'sw', swe = 'sv', tam = 'ta', tel = 'te', tgk = 'tg', tgl = 'tl',
  tha = 'th', tur = 'tr', ukr = 'uk', urd = 'ur', uzb = 'uz', vie = 'vi',
  wel = 'cy', cym = 'cy', yor = 'yo', zho = 'zh', zul = 'zu',
}

local function short_language(code)
  code = tostring(code or ''):lower()
  if code == '' then return 'und' end
  return SHORT_LANGUAGE[code] or code
end

local function sanitize_filename(name)
  name = tostring(name or ''):gsub('[\\/:*?"<>|]', ' ')
  name = name:gsub('[%c]+', ' '):gsub('%s+', ' ')
  return trim(name)
end

local function tokenize(name)
  local text = strip_ext(name)
  text = text:gsub('[%[%]%(%){}]', ' ')
  text = text:gsub('[%._%-]', ' ')
  text = text:gsub('[^%w]+', ' ')
  local out = {}
  for token in text:gmatch('%S+') do out[#out + 1] = token end
  return out
end

-- Position of the first strong release tag, or #name + 1.
local function earliest_tag_pos(name)
  local text = tostring(name):lower():gsub('[%._]', ' ')
  local best
  for _, tag in ipairs(STRONG_TAGS) do
    local init = 1
    while true do
      local a, b = text:find(tag, init, true)
      if not a then break end
      local before = a == 1 and '' or text:sub(a - 1, a - 1)
      local after = b == #text and '' or text:sub(b + 1, b + 1)
      if (before == '' or before:match('%W')) and (after == '' or after:match('%W')) then
        if not best or a < best then best = a end
        break
      end
      init = a + 1
    end
  end
  return best or (#text + 1)
end

local function title_from_tokens(tokens, stop)
  stop = math.min(stop or #tokens, #tokens)
  local out = {}
  for i = 1, stop do
    local token = tokens[i]
    if not TECH_TOKEN[token:lower()] then out[#out + 1] = token end
  end
  while #out > 0 and JUNK_TOKEN[out[#out]:lower()] do out[#out] = nil end
  return trim(table.concat(out, ' '))
end

-- Returns title, year for a movie-like name.
local function parse_movie(name)
  local cut = earliest_tag_pos(name)
  local head = tostring(name):sub(1, cut - 1)
  local tokens = tokenize(head)

  local last_year
  for i, token in ipairs(tokens) do
    local n = tonumber(token)
    if n and n >= 1900 and n <= 2035 then last_year = i end
  end

  -- A movie called "1917" or "2012": don't treat the only leading number as
  -- the release year.
  if last_year == 1 then last_year = nil end

  local title = title_from_tokens(tokens, last_year and (last_year - 1) or #tokens)
  local year = last_year and tokens[last_year] or nil

  if #title < 2 then
    title = title_from_tokens(tokens, #tokens)
    year = nil
  end
  return title, year
end

-- SxxEyy, Season x Episode y, or 5x14.  Returns season, episode, start_pos.
local function find_series_marker(name)
  local text = tostring(name):lower()
  local a, _, s, e = text:find('s(%d%d?)%s*[%._%-]?%s*e(%d%d%d?)')
  if a then return tonumber(s), tonumber(e), a end
  a, _, s, e = text:find('season%s*(%d%d?)%s*[%._%-]?%s*episode%s*(%d%d%d?)')
  if a then return tonumber(s), tonumber(e), a end
  a, _, s, e = text:find('(%d%d?)x(%d%d%d?)')
  if a and tonumber(s) <= 50 and tonumber(e) <= 200 then
    return tonumber(s), tonumber(e), a
  end
  return nil
end

local function season_from_dir(dir)
  if not dir or dir == '' then return nil end
  local s = dir:match('[Ss]eason%s*(%d%d?)')
  if s then return tonumber(s) end
  s = dir:match('[Ss](%d%d?)%f[%D]')
  if s then return tonumber(s) end
  return nil
end

-- Title taken from the containing folder (for S04/E08 style libraries).
local function series_dir_title(dir)
  if not dir or dir == '' then return nil end
  local cut = earliest_tag_pos(dir)
  local head = dir:sub(1, cut - 1)
  local tokens = tokenize(head)
  local out = {}
  for _, token in ipairs(tokens) do
    local lower = token:lower()
    if not lower:match('^s%d+$') and not lower:match('^season%d*$')
      and lower ~= 'complete' and lower ~= 'series' then
      out[#out + 1] = token
    end
  end
  local last_year
  for i, token in ipairs(out) do
    local n = tonumber(token)
    if n and n >= 1900 and n <= 2035 then last_year = i end
  end
  if last_year then
    for i = #out, last_year, -1 do table.remove(out, i) end
  end
  return trim(table.concat(out, ' '))
end

local function extract_group(raw_name)
  local tail = tostring(raw_name):match('%-([^%s]+)$')
  if not tail then return nil end
  tail = tail:gsub('^%[', ''):gsub('%]$', '')
  local group = tail:match('^([%w]+)')
  if group and #group >= 2 and not group:match('^%d+$') then return group end
  return nil
end

local function token_set(name)
  local set = {}
  for _, token in ipairs(tokenize(name)) do
    token = token:lower()
    if #token >= 2 then set[token] = true end
  end
  return set
end

-- Title from the video's folder, falling back to the folder above it (for
-- libraries shaped like ".../Show 720p.../S04/E08 - Episode.mkv").
local function folder_title(dir_name, ancestor_name)
  local title = series_dir_title(dir_name)
  if (not title or #title < 2) and ancestor_name and ancestor_name ~= '' then
    title = series_dir_title(ancestor_name)
  end
  return title
end

-- Build a media description from a filename, its parent folder, and the
-- folder above that.
local function build_info(name, dir_name, ancestor_name)
  if not name or name == '' then return nil end
  local raw_name = name
  name = strip_ext(name)
  local info = {
    name = name,
    raw_name = raw_name,
    dir_name = dir_name or '',
    ancestor_name = ancestor_name or '',
  }

  local season, episode, pos = find_series_marker(name)
  if season and episode then
    info.type = 'series'
    info.season = season
    info.episode = episode
    local before = name:sub(1, pos - 1)
    local title = parse_movie(before)
    if not title or #title < 2 then title = folder_title(dir_name, ancestor_name) end
    info.title = title
  else
    local dir_season = season_from_dir(dir_name)
    local ep = name:match('^[Ee](%d%d%d?)') or name:match('[Ee]pisode%s*(%d%d%d?)')
    if dir_season and ep then
      info.type = 'series'
      info.season = dir_season
      info.episode = tonumber(ep)
      info.title = folder_title(dir_name, ancestor_name)
    end
  end

  if info.type ~= 'series' then
    local title, year = parse_movie(name)
    info.type = 'movie'
    info.title = title
    info.year = year
  end

  if (not info.title or #info.title < 2) and dir_name and dir_name ~= '' then
    local title, year = parse_movie(dir_name)
    if (not title or #title < 2) and ancestor_name and ancestor_name ~= '' then
      title, year = parse_movie(ancestor_name)
    end
    if title and #title >= 2 then
      info.title = title
      if not info.year and year then info.year = year end
    end
  end

  if not info.title or #info.title < 2 then return nil end

  info.group = extract_group(raw_name)
  info.tokens = token_set(name)
  info.tags = {}
  for token in pairs(info.tokens) do
    if TECH_TOKEN[token] then info.tags[token] = true end
  end
  return info
end

-- OpenSubtitles 64-bit hash, computed without 64-bit integers.
local function compute_hash(path)
  local file = io.open(path, 'rb')
  if not file then return nil end
  local size = file:seek('end')
  if not size then file:close() return nil end
  -- The algorithm only defines hashes for files with two full 64 KiB
  -- windows.  This also matches Subliminal's implementation.
  if size < 131072 then file:close() return nil end

  local hi = math.floor(size / 4294967296)
  local lo = size % 4294967296

  local function add64(hi_word, lo_word)
    lo = lo + lo_word
    if lo >= 4294967296 then
      lo = lo - 4294967296
      hi = hi + 1
    end
    hi = hi + hi_word
    if hi >= 4294967296 then hi = hi - 4294967296 end
  end

  local function add_chunk(chunk)
    if #chunk < 8 then return end
    local b1, b2, b3, b4, b5, b6, b7, b8 = chunk:byte(1, 8)
    add64(
      b5 + b6 * 256 + b7 * 65536 + b8 * 16777216,
      b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
    )
  end

  file:seek('set', 0)
  for _ = 1, 8192 do add_chunk(file:read(8)) end
  file:seek('set', size - 65536)
  for _ = 1, 8192 do add_chunk(file:read(8)) end
  file:close()

  return string.format('%08x%08x', hi, lo), size
end

-- ---------------------------------------------------------------------------
-- network
-- ---------------------------------------------------------------------------

local TIMEOUT = tonumber(opts.timeout) or 15

local function curl_json_async(url, callback)
  local args = {
    'curl', '-sL', '--max-time', tostring(TIMEOUT),
    '-H', 'X-User-Agent: ' .. USER_AGENT,
    '-H', 'Accept: application/json',
    url,
  }
  mp.command_native_async({
    name = 'subprocess',
    args = args,
    capture_stdout = true,
    capture_stderr = true,
    playback_only = false,
  }, function(success, result, error)
    if not success then return callback(nil, error or 'could not run curl') end
    if not result or result.status ~= 0 then
      local err = result and (result.stderr or result.error_string) or error
      return callback(nil, trim(err or 'network error'))
    end
    local data, parse_error = utils.parse_json(result.stdout or '')
    if type(data) ~= 'table' then
      return callback(nil, parse_error or 'invalid API response')
    end
    callback(data)
  end)
end

local function cache_dir()
  local dir = mp.command_native({ 'expand-path', opts.cache_dir })
  if not dir or dir == '' or dir:sub(1, 1) ~= '/' then
    dir = mp.command_native({ 'expand-path', '~~/cache/opensubs' })
  end
  if not dir or dir == '' or dir:sub(1, 1) ~= '/' then
    dir = (os.getenv('HOME') or '') .. '/.config/mpv/cache/opensubs'
  end
  return dir
end

local function ensure_cache_dir()
  local dir = cache_dir()
  if dir and dir ~= '' then
    utils.subprocess({ args = { 'mkdir', '-p', dir }, playback_only = false })
  end
  return dir
end

local function download_async(url, destination, callback)
  local dir = destination:match('^(.*)/[^/]+$')
  if dir then
    utils.subprocess({ args = { 'mkdir', '-p', dir }, playback_only = false })
  end
  local part = destination .. '.part'
  os.remove(part)
  local args = {
    'curl', '-sL', '--fail', '--max-time', '60',
    '-H', 'X-User-Agent: ' .. USER_AGENT,
    '-o', part, url,
  }
  mp.command_native_async({
    name = 'subprocess',
    args = args,
    capture_stdout = true,
    capture_stderr = true,
    playback_only = false,
  }, function(success, result, error)
    if not success then
      os.remove(part)
      return callback(false, error or 'could not run curl')
    end
    if not result or result.status ~= 0 then
      os.remove(part)
      local err = result and (result.stderr or result.error_string) or error
      return callback(false, trim(err or ('download failed (' .. tostring(result and result.status) .. ')')))
    end
    if not is_valid_subtitle(part) then
      os.remove(part)
      return callback(false, 'the server did not return a subtitle file')
    end
    os.remove(destination)
    local ok, rename_error = os.rename(part, destination)
    if not ok then
      os.remove(part)
      return callback(false, rename_error or 'could not save subtitle')
    end
    callback(true)
  end)
end

-- ---------------------------------------------------------------------------
-- OpenSubtitles API
-- ---------------------------------------------------------------------------

local function search_hash(hash, size, language, callback)
  local url = string.format(
    '%s/search/moviehash-%s/moviebytesize-%s/sublanguageid-%s',
    API, hash, string.format('%d', size), url_encode(language))
  curl_json_async(url, callback)
end

local function search_imdb(imdb, info, language, callback)
  local id = tostring(imdb):gsub('^tt', '')
  local parts = { API, 'search', 'imdbid-' .. id }
  if info.type == 'series' and info.season and info.episode then
    parts[#parts + 1] = 'season-' .. tostring(info.season)
    parts[#parts + 1] = 'episode-' .. tostring(info.episode)
  end
  parts[#parts + 1] = 'sublanguageid-' .. url_encode(language)
  curl_json_async(table.concat(parts, '/'), callback)
end

local function search_query(info, language, callback)
  local parts = { API, 'search', 'query-' .. url_encode(info.title) }
  if info.type == 'series' then
    if info.season then parts[#parts + 1] = 'season-' .. tostring(info.season) end
    if info.episode then parts[#parts + 1] = 'episode-' .. tostring(info.episode) end
  elseif info.year then
    parts[#parts + 1] = 'year-' .. tostring(info.year)
  end
  parts[#parts + 1] = 'sublanguageid-' .. url_encode(language)
  curl_json_async(table.concat(parts, '/'), callback)
end

local function resolve_imdb(info, callback)
  if not info.title or #info.title < 2 then return callback(nil) end
  local kind = info.type == 'series' and 'series' or 'movie'
  local url = string.format(
    'https://v3-cinemeta.strem.io/catalog/%s/top/search=%s.json',
    kind, url_encode(info.title))
  curl_json_async(url, function(data)
    local metas = data and data.metas
    if type(metas) ~= 'table' then return callback(nil) end

    local wanted = name_key(info.title)
    local best, best_score = nil, 0
    for _, meta in ipairs(metas) do
      local score = 0
      local name = name_key(meta.name)
      if name == wanted then
        score = score + 100
      elseif name:find(wanted, 1, true) or wanted:find(name, 1, true) then
        score = score + 50
      end
      if info.year and tostring(meta.releaseInfo or ''):find(tostring(info.year), 1, true) then
        score = score + 80
      end
      if meta.type == info.type then score = score + 10 end
      if tostring(meta.imdb_id or ''):match('^tt%d+$') then score = score + 5 end
      if score > best_score then best, best_score = meta, score end
    end

    if best and best_score >= 50 then
      debug('resolved', info.title, '->', best.name, best.imdb_id)
      callback(best.imdb_id, best)
    else
      callback(nil)
    end
  end)
end

-- ---------------------------------------------------------------------------
-- result filtering and ranking
-- ---------------------------------------------------------------------------

local function display_name(item)
  local name = item.SubFileName or item.MovieReleaseName or ('Subtitle ' .. tostring(item.IDSubtitleFile))
  return trim(tostring(name):gsub('%.[A-Za-z0-9]+$', ''))
end

local function subtitle_ext(item)
  local allowed = { srt = true, ass = true, ssa = true, sub = true, vtt = true }
  local fmt = tostring(item.SubFormat or ''):lower()
  if allowed[fmt] then return fmt end
  local ext = tostring(item.SubFileName or ''):lower():match('%.([a-z0-9]+)$')
  if ext and allowed[ext] then return ext end
  return 'srt'
end

local function is_hi(item)
  return item.SubHearingImpaired == '1' or tonumber(item.SubHearingImpaired) == 1
end

-- ---------------------------------------------------------------------------
-- where downloaded subtitles are written
-- ---------------------------------------------------------------------------

local writable_dirs = {}

-- Check once per directory whether subtitles can be written next to the video.
local function writable_dir(dir)
  if not dir or dir == '' then return false end
  if writable_dirs[dir] ~= nil then return writable_dirs[dir] end
  local probe = dir .. '/.opensubs-write-test'
  local file = io.open(probe, 'wb')
  local ok = file ~= nil
  if file then
    file:close()
    os.remove(probe)
  end
  writable_dirs[dir] = ok
  return ok
end

local function video_dir(path)
  return tostring(path or ''):match('^(.*)/[^/]+$')
end

-- Readable cache name.  Episodes must not share one name, otherwise the
-- fallback (read-only folders, streams) would overwrite the previous episode.
local function cache_base(info)
  local base = sanitize_filename(info.name or '')
  if base == '' and info.type == 'series' then
    local title = sanitize_filename(info.title or '')
    if title ~= '' then
      base = string.format('%s.S%02dE%02d', title,
        tonumber(info.season) or 0, tonumber(info.episode) or 0)
    end
  end
  if base == '' then base = sanitize_filename(info.title or 'subtitle') end
  if base == '' then base = 'subtitle' end
  return base:sub(1, 120)
end

-- Prefer <video folder>/<video name>.<ext> so mpv loads the subtitle
-- automatically and it stays with its episode or movie.  When more than one
-- language is configured, add the language code to keep tracks apart:
-- <video name>.<lang>.<ext>.  Fall back to the cache (streams, read-only
-- libraries) with a human-readable, per-episode name.
local function destination_path(info, item, auto)
  local ext = subtitle_ext(item)
  local lang = short_language(item.SubLanguageID)
  if info.is_local and info.path and info.name and info.name ~= '' then
    local dir = video_dir(info.path)
    if dir and writable_dir(dir) then
      local suffix = #LANGUAGES > 1 and ('.' .. lang) or ''
      return string.format('%s/%s%s.%s', dir, info.name, suffix, ext), true
    end
  end
  local dir = ensure_cache_dir()
  if not dir then return nil end
  local base = cache_base(info)
  return string.format('%s/%s.%s%s.%s', dir, base, lang, auto and '.auto' or '', ext), false
end

-- Check that a result's embedded metadata really belongs to the playing title.
-- OpenSubtitles hashes only cover the file size plus 128 KiB, so collisions
-- between different releases do happen; never trust a hash alone for auto.
local function metadata_verified(item, info)
  if not info then return false end

  if info.type == 'series' then
    local expected = tostring(info.imdb or ''):gsub('^tt', '')
    local parent = tostring(item.SeriesIMDBParent or '')
    if parent ~= '' and parent ~= '0' then
      return expected ~= '' and parent == expected
    end
    local wanted = name_key(info.title)
    local movie_name = name_key(item.MovieName)
    return wanted ~= '' and (movie_name == wanted or movie_name:find(wanted, 1, true) ~= nil)
  end

  local wanted = name_key(info.title)
  local movie_name = name_key(item.MovieName)
  if wanted == '' or movie_name == '' then return false end
  local title_matches = movie_name == wanted
    or movie_name:find(wanted, 1, true) ~= nil
    or wanted:find(movie_name, 1, true) ~= nil
  if not title_matches then return false end

  local year = tonumber(item.MovieYear)
  if year and year > 0 and info.year and math.abs(year - tonumber(info.year)) > 1 then
    return false
  end
  return true
end

local function rank(item, info)
  local verified = metadata_verified(item, info)
  local score = 0
  local matched = tostring(item.MatchedBy or '')
  if matched == 'moviehash' then
    -- A hash match whose metadata points at another film is almost certainly
    -- a collision.  Keep it visible, but don't let it outrank real matches.
    score = score + (verified and 100000 or 2000)
  elseif matched == 'imdbid' then
    score = score + 5000
  else
    score = score + 1000
  end
  if verified then score = score + 20000 end

  local downloads = tonumber(item.SubDownloadsCnt) or 0
  if downloads > 0 then
    score = score + math.min(3000, math.floor(math.log(downloads + 10) / math.log(10) * 600))
  end

  local rating = tonumber(item.SubRating) or 0
  score = score + rating * 150

  if info.tokens then
    local sub_tokens = token_set(table.concat({
      item.SubFileName or '', item.MovieReleaseName or '',
    }, ' '))
    local matched_tokens, total = 0, 0
    for token in pairs(info.tokens) do
      total = total + 1
      if sub_tokens[token] then matched_tokens = matched_tokens + 1 end
    end
    if total > 0 then
      score = score + (matched_tokens / total) * 3000
    end
  end

  if info.group then
    local haystack = table.concat({ item.SubFileName or '', item.MovieReleaseName or '' }, ' '):lower()
    if haystack:find(info.group:lower(), 1, true) then score = score + 1000 end
  end

  if info.tags then
    local sub_tokens = token_set(table.concat({ item.SubFileName or '', item.MovieReleaseName or '' }, ' '))
    local tag_hits = 0
    for tag in pairs(info.tags) do
      if sub_tokens[tag] then tag_hits = tag_hits + 1 end
    end
    score = score + math.min(1200, tag_hits * 200)
  end

  local fps = tonumber(item.MovieFPS)
  if fps and info.fps and math.abs(fps - info.fps) < 0.05 then
    score = score + 400
  end

  if tostring(item.SubFormat or ''):lower() == 'srt' then score = score + 100 end
  if is_hi(item) then score = score - 600 end

  return score
end

local function prepare_results(info, items)
  local out = {}
  for _, item in ipairs(items) do
    local language = tostring(item.SubLanguageID or ''):lower()
    local keep = LANGUAGE_SET[language] == true
    if keep and opts.hi == 'exclude' and is_hi(item) then keep = false end
    if keep and opts.hi == 'only' and not is_hi(item) then keep = false end

    if keep and info.type == 'series' then
      local season = tonumber(item.SeriesSeason)
      local episode = tonumber(item.SeriesEpisode)
      if season and season > 0 and info.season and season ~= info.season then keep = false end
      if episode and episode > 0 and info.episode and episode ~= info.episode then keep = false end
    elseif keep and info.year then
      local year = tonumber(item.MovieYear)
      if year and year > 0 and math.abs(year - tonumber(info.year)) > 1 then keep = false end
    end

    if keep then
      item._score = rank(item, info)
      out[#out + 1] = item
    end
  end
  table.sort(out, function(a, b)
    if a._score == b._score then
      return (tonumber(a.SubDownloadsCnt) or 0) > (tonumber(b.SubDownloadsCnt) or 0)
    end
    return a._score > b._score
  end)
  return out
end

local function hint_for(item, info)
  local hints = {}
  if is_hi(item) then hints[#hints + 1] = 'HI' end
  local rating = tonumber(item.SubRating) or 0
  if rating > 0 then hints[#hints + 1] = string.format('★ %.1f', rating) end
  local downloads = tonumber(item.SubDownloadsCnt) or 0
  if downloads > 0 then hints[#hints + 1] = fmt_count(downloads) end
  if item.MatchedBy == 'moviehash' then
    if metadata_verified(item, info) then
      hints[#hints + 1] = 'hash match'
    else
      hints[#hints + 1] = 'hash mismatch'
    end
  end
  local fps = tonumber(item.MovieFPS)
  if fps and fps > 0 then hints[#hints + 1] = string.format('%.2f fps', fps) end
  local language = tostring(item.SubLanguageID or ''):lower()
  if #LANGUAGES > 1 or language ~= 'eng' then hints[#hints + 1] = language end
  return table.concat(hints, ' · ')
end

-- ---------------------------------------------------------------------------
-- uosc menus
-- ---------------------------------------------------------------------------

local HAS_UOSC = mp.find_config_file('scripts/uosc/main.lua') ~= nil
local HAS_YT_LAYOUT = mp.find_config_file('scripts/mpv-youtube-layout.lua') ~= nil
local YT_SCRIPT = 'mpv_youtube_layout'
local input_ok, input = pcall(require, 'mp.input')

local function yt_menu(action, data)
  if not HAS_YT_LAYOUT then return false end
  mp.commandv('script-message-to', YT_SCRIPT, 'opensubs-menu', action, utils.format_json(data))
  return true
end

local function show_menu(data)
  debug('show-menu:', tostring(data.type), tostring(data.title), 'items:', tostring(#(data.items or {})))
  if HAS_UOSC then
    mp.commandv('script-message-to', 'uosc', 'open-menu', utils.format_json(data))
    return
  end
  if yt_menu('open', data) then return end
  if input_ok and input then
    local labels, map = {}, {}
    for _, item in ipairs(data.items or {}) do
      if item.selectable ~= false and item.value then
        labels[#labels + 1] = (item.title or '') .. (item.hint and ('   [' .. item.hint .. ']') or '')
        map[#map + 1] = item
      end
    end
    input.select(data.title or 'Subtitles', labels, {
      on_select = function(index)
        local item = map[index]
        if item and item.value then mp.command(item.value) end
      end,
    })
  else
    notify('uosc is required for the subtitle menu', 5)
  end
end

local function update_menu(data)
  debug('update-menu:', tostring(data.type), tostring(data.title), 'items:', tostring(#(data.items or {})))
  if HAS_UOSC then
    mp.commandv('script-message-to', 'uosc', 'update-menu', utils.format_json(data))
  elseif HAS_YT_LAYOUT then
    yt_menu('update', data)
  end
end

local function close_menu(menu_type)
  if HAS_UOSC then
    mp.commandv('script-message-to', 'uosc', 'close-menu', menu_type)
  elseif HAS_YT_LAYOUT then
    yt_menu('close', { type = menu_type })
  end
end

local function menu_title(info)
  if info.type == 'series' and info.season and info.episode then
    return string.format('%s S%02dE%02d', info.title, info.season, info.episode)
  end
  if info.year then return string.format('%s (%s)', info.title, info.year) end
  return info.title
end

local state = {
  last_info = nil,
  last_results = nil,
  results_by_id = {},
  request = 0,
}

local function result_items(info, results)
  local items = {}
  state.results_by_id = {}
  local limit = tonumber(opts.menu_limit) or 40
  for i = 1, math.min(#results, limit) do
    local item = results[i]
    local id = tostring(item.IDSubtitleFile or '')
    if id ~= '' then
      state.results_by_id[id] = { item = item, info = info }
      items[#items + 1] = {
        title = display_name(item),
        hint = hint_for(item, info),
        value = 'script-message-to ' .. SCRIPT .. ' download ' .. id,
        keep_open = true,
      }
    end
  end
  return items
end

local open_menu -- forward declaration; defined below

local function show_results()
  if not state.last_info or not state.last_results then
    return open_menu()
  end
  local items = result_items(state.last_info, state.last_results)
  local selected_index = #items > 0 and 1 or nil
  if #items == 0 then
    items = {
      { title = 'No subtitles found', align = 'center', muted = true, italic = true, selectable = false },
      { title = 'Search again', icon = 'refresh', align = 'center', value = 'script-message-to ' .. SCRIPT .. ' open-menu' },
    }
  end
  show_menu({
    type = MENU_TYPE,
    title = 'Subtitles: ' .. menu_title(state.last_info),
    footnote = tostring(#state.last_results) .. ' results · OpenSubtitles · ' .. table.concat(LANGUAGES, ', '),
    search_style = 'on_demand',
    items = items,
    selected_index = selected_index,
  })
end

local function show_loading(info)
  show_menu({
    type = MENU_TYPE,
    title = 'Subtitles: ' .. menu_title(info),
    footnote = 'OpenSubtitles',
    search_style = 'disabled',
    items = {
      { title = 'Searching…', icon = 'spinner', align = 'center', selectable = false, muted = true },
    },
  })
end

local function show_error(message)
  show_menu({
    type = MENU_TYPE,
    title = 'Subtitles',
    search_style = 'disabled',
    items = {
      { title = 'Search failed', icon = 'error', align = 'center', selectable = false },
      { title = tostring(message), align = 'center', muted = true, italic = true, selectable = false },
      { title = 'Retry', icon = 'refresh', align = 'center', value = 'script-message-to ' .. SCRIPT .. ' open-menu' },
    },
  })
end

-- ---------------------------------------------------------------------------
-- search
-- ---------------------------------------------------------------------------

local function get_video_info()
  local path = mp.get_property('path') or ''
  if path == '' then return nil end
  local is_local = path:sub(1, 1) == '/'
  local name, dir_name, ancestor_name = '', '', ''
  if is_local then
    local dir, filename = path:match('^(.*)/([^/]+)$')
    if not filename then return nil end
    name = filename
    dir_name = dir and dir:match('([^/]+)$') or ''
    local upper = dir and dir:match('^(.*)/[^/]+$')
    ancestor_name = upper and upper:match('([^/]+)$') or ''
  else
    name = mp.get_property('media-title') or ''
    if name == '' then return nil end
    name = name:gsub('%s+%-%s+', ' ')
  end

  local info = build_info(name, dir_name, ancestor_name)
  if not info then return nil end
  info.path = path
  info.is_local = is_local
  info.fps = tonumber(mp.get_property('container-fps')) or tonumber(mp.get_property('estimated-vf-fps'))
  info.duration = tonumber(mp.get_property('duration'))

  if is_local then
    local hash, size = compute_hash(path)
    info.hash, info.size = hash, size
  end
  return info
end

function open_menu()
  local info = get_video_info()
  if not info then
    notify('No video loaded', 3)
    return
  end

  state.request = state.request + 1
  local request = state.request
  debug('searching:', info.type, info.title, info.season or '', info.episode or '')
  show_loading(info)

  local pending = 1
  local finished = false
  local collected, by_id = {}, {}

  local function add(list)
    if type(list) ~= 'table' then return end
    for _, item in ipairs(list) do
      local id = tostring(item.IDSubtitleFile or '')
      if id ~= '' then
        local existing = by_id[id]
        if not existing then
          by_id[id] = item
          collected[#collected + 1] = item
        elseif item.MatchedBy == 'moviehash' then
          existing.MatchedBy = 'moviehash'
        end
      end
    end
  end

  local function finish()
    if finished then return end
    finished = true
    if request ~= state.request then return end

    local results = prepare_results(info, collected)
    debug('results:', #collected, 'kept:', #results)
    state.last_info = info
    state.last_results = results
    show_results()
  end

  -- One "unit" of pending work.  Nested requests are started before the outer
  -- unit is decremented, so the finish callback cannot fire early.
  local function spawn(fn, starter)
    pending = pending + 1
    local called = false
    starter(function(list, error)
      if called then return end
      called = true
      if error then debug('request failed:', tostring(error)) end
      if type(list) == 'table' then add(list) end
      fn()
      pending = pending - 1
      if pending == 0 then finish() end
    end)
  end

  for _, language in ipairs(LANGUAGES) do
    if info.hash and info.size then
      spawn(function() end, function(cb) search_hash(info.hash, info.size, language, cb) end)
    end
    spawn(function() end, function(cb) search_query(info, language, cb) end)
  end

  spawn(function() end, function(cb)
    resolve_imdb(info, function(imdb, meta)
      if imdb then
        info.imdb = imdb
        info.meta = meta
        for _, language in ipairs(LANGUAGES) do
          spawn(function() end, function(cb2) search_imdb(imdb, info, language, cb2) end)
        end
      end
      cb()
    end)
  end)

  pending = pending - 1
  if pending == 0 then finish() end
end

-- ---------------------------------------------------------------------------
-- download / load
-- ---------------------------------------------------------------------------

local function cache_key(info)
  if info.hash and info.size then
    return info.hash .. '-' .. string.format('%d', info.size)
  end
  return tostring(info.name or 'stream'):gsub('[^%w%-%._]', '_'):sub(1, 80)
end

local exts = { 'srt', 'ass', 'ssa', 'sub', 'vtt' }

local function find_auto_cache(info, language)
  local lang = short_language(language)
  local candidates, seen = {}, {}

  local function add(path)
    if path and not seen[path] then
      seen[path] = true
      candidates[#candidates + 1] = path
    end
  end

  -- Subtitles already sitting next to the video.  Normally mpv loads these
  -- through sub-auto, but auto must reuse them if it did not.
  if info.is_local and info.path and info.name and info.name ~= '' then
    local dir = video_dir(info.path)
    if dir then
      for _, ext in ipairs(exts) do
        add(string.format('%s/%s.%s.%s', dir, info.name, lang, ext))
        add(string.format('%s/%s.%s', dir, info.name, ext))
      end
    end
  end

  -- Readable cache name used by this version.
  local dir = cache_dir()
  if dir then
    local base = cache_base(info)
    for _, ext in ipairs(exts) do
      add(string.format('%s/%s.%s.auto.%s', dir, base, lang, ext))
    end

    -- Numeric hash names left by older versions.
    local key = cache_key(info)
    for _, ext in ipairs(exts) do
      add(string.format('%s/%s.%s.auto.%s', dir, key, language, ext))
    end
  end

  for _, path in ipairs(candidates) do
    if is_valid_subtitle(path) then return path end
  end
  return nil
end

local function status_items(title, subtitle, icon)
  local items = {}
  if icon then
    items[#items + 1] = { title = title, icon = icon, align = 'center', selectable = false }
  else
    items[#items + 1] = { title = title, align = 'center', selectable = false, muted = true }
  end
  if subtitle then
    items[#items + 1] = {
      title = subtitle, align = 'center', muted = true, italic = true, selectable = false,
    }
  end
  return items
end

local function open_status(title, subtitle, icon)
  show_menu({
    type = STATUS_TYPE,
    title = 'Subtitles',
    search_style = 'disabled',
    items = status_items(title, subtitle, icon),
  })
end

local function update_status(title, subtitle, icon, extra_items)
  local items = status_items(title, subtitle, icon)
  for _, item in ipairs(extra_items or {}) do items[#items + 1] = item end
  update_menu({ type = STATUS_TYPE, title = 'Subtitles', search_style = 'disabled', items = items })
end

local function load_subtitle(path, item, info)
  local title = display_name(item)
  local language = short_language(item.SubLanguageID)
  if title == '' or title == 'nil' then title = info.title end
  title = title:gsub('[\r\n]+', ' ')
  local loaded = mp.commandv('sub-add', path, 'select', title, language)
  if not loaded then
    loaded = mp.commandv('sub-add', path, 'auto', title, language)
  end
  return loaded
end

local function download_failed(message)
  update_status('Download failed', tostring(message), 'error', {
    {
      title = 'Back to results', icon = 'arrow_back', align = 'center', keep_open = true,
      value = 'script-message-to ' .. SCRIPT .. ' reopen',
    },
    {
      title = 'Search again', icon = 'refresh', align = 'center', keep_open = true,
      value = 'script-message-to ' .. SCRIPT .. ' open-menu',
    },
  })
end

local function download_entry(entry)
  local item, info = entry.item, entry.info
  local id = tostring(item.IDSubtitleFile)
  local destination, is_sidecar = destination_path(info, item, false)
  if not destination then return notify('Cannot create subtitle cache directory', 5) end
  debug('saving subtitle to:', destination)

  open_status('Downloading…', display_name(item), 'spinner')

  local function done(ok, error)
    if not ok then
      debug('download failed:', tostring(error))
      return download_failed(error)
    end
    if not load_subtitle(destination, item, info) then
      return download_failed('could not load the subtitle into mpv')
    end
    update_status('Subtitles loaded', display_name(item), 'check')
    mp.add_timeout(2.5, function() close_menu(STATUS_TYPE) end)
    notify('Subtitles loaded: ' .. display_name(item), 3)
  end

  -- A cache entry is reused; a sidecar selected from the menu is always
  -- downloaded so picking a different result replaces it.
  if not is_sidecar and is_valid_subtitle(destination) then
    debug('using cached subtitle:', destination)
    return done(true)
  end

  local primary = STREMIO_DOWNLOAD .. id
  download_async(primary, destination, function(ok, error)
    if ok then return done(true) end
    debug('primary download failed:', tostring(error))

    local fallback = item.SubDownloadLink
    if fallback and fallback ~= '' then
      fallback = tostring(fallback):gsub('%.gz$', '')
      download_async(fallback, destination, function(fallback_ok, fallback_error)
        done(fallback_ok, fallback_error or error)
      end)
    else
      done(false, error)
    end
  end)
end

-- ---------------------------------------------------------------------------
-- automatic hash-matched downloads
-- ---------------------------------------------------------------------------

local function has_subtitle()
  local tracks = mp.get_property_native('track-list') or {}
  for _, track in ipairs(tracks) do
    -- Forced tracks only cover foreign dialogue, not the whole film.
    if track.type == 'sub' and not track.forced then return true end
  end
  return false
end

local function auto_pick(list, info)
  local verified = {}
  for _, item in ipairs(list) do
    if metadata_verified(item, info) then verified[#verified + 1] = item end
  end
  local filtered = prepare_results(info, verified)
  return filtered[1]
end

local function auto_download(info, item, language)
  local destination = destination_path(info, item, true)
  if not destination then return end
  debug('auto: downloading', display_name(item), 'to', destination)

  local function done(ok, error)
    if not ok then return debug('auto download failed:', tostring(error)) end
    if load_subtitle(destination, item, info) then
      notify('Subtitles loaded (hash match)', 4)
      debug('auto: loaded', destination)
    end
  end

  if is_valid_subtitle(destination) then return done(true) end

  local primary = STREMIO_DOWNLOAD .. tostring(item.IDSubtitleFile)
  download_async(primary, destination, function(ok, error)
    if ok then return done(true) end
    local fallback = item.SubDownloadLink
    if fallback and fallback ~= '' then
      fallback = tostring(fallback):gsub('%.gz$', '')
      download_async(fallback, destination, done)
    else
      done(false, error)
    end
  end)
end

local function auto_try_language(info, index)
  local language = LANGUAGES[index]
  if not language or not info.hash or not info.size then return end
  debug('auto: checking hash matches in', language)
  search_hash(info.hash, info.size, language, function(list)
    if type(list) == 'table' and #list > 0 then
      local item = auto_pick(list, info)
      if item then return auto_download(info, item, language) end
    end
    debug('auto: no hash match in', language)
    auto_try_language(info, index + 1)
  end)
end

local function auto_run()
  if opts.auto ~= 'hash' then return end
  local info = get_video_info()
  if not info or not info.is_local or not info.hash or not info.size then
    debug('auto: not a local file with a usable hash')
    return
  end
  if info.duration and info.duration < (tonumber(opts.min_duration) or 900) then
    debug('auto: video too short')
    return
  end
  if has_subtitle() then
    debug('auto: skipped, the video already has subtitles')
    return
  end

  local current_tracks = mp.get_property_native('current-tracks/video')
  if not current_tracks then
    debug('auto: no video track')
    return
  end

  for _, language in ipairs(LANGUAGES) do
    local cached = find_auto_cache(info, language)
    if cached then
      debug('auto: cached hash match', cached)
      local item = { SubFileName = cached:match('([^/]+)$'), SubLanguageID = language }
      if load_subtitle(cached, item, info) then
        notify('Subtitles loaded (hash match)', 4)
        return
      end
    end
  end

  if info.type == 'series' then
    -- The IMDb parent id is what makes hash collisions harmless.  Without
    -- it, don't auto-download anything.
    resolve_imdb(info, function(imdb)
      if not imdb then
        debug('auto: could not verify the series, skipping')
        return
      end
      info.imdb = imdb
      auto_try_language(info, 1)
    end)
  else
    auto_try_language(info, 1)
  end
end

-- ---------------------------------------------------------------------------
-- messages and bindings
-- ---------------------------------------------------------------------------

mp.register_script_message('open-menu', open_menu)
mp.register_script_message('reopen', show_results)

mp.register_script_message('download', function(id)
  local entry = state.results_by_id[tostring(id)]
  if entry then
    download_entry(entry)
  else
    notify('That subtitle is no longer in the list', 3)
  end
end)

local key = trim(opts.key or '')
if key ~= '' then
  mp.add_key_binding(key, 'open-menu', open_menu)
else
  mp.add_key_binding(nil, 'open-menu', open_menu)
end

local function override_uosc()
  if not HAS_UOSC then return end
  mp.commandv('script-message-to', 'uosc', 'overwrite-binding',
    'download-subtitles', 'script-binding ' .. SCRIPT .. '/open-menu')
end

mp.register_script_message('uosc-version', function()
  override_uosc()
end)
if HAS_UOSC then
  mp.add_timeout(0.5, override_uosc)
  mp.add_timeout(2.0, override_uosc)
  mp.add_timeout(5.0, override_uosc)
end

mp.register_event('file-loaded', function()
  local path = mp.get_property('path')
  debug('auto: file loaded', tostring(path))
  mp.add_timeout(0.5, function()
    if mp.get_property('path') == path then
      auto_run()
    else
      debug('auto: path changed before the check, skipping')
    end
  end)
end)

-- Test hook: harmless in mpv, useful for checking the filename parser with a
-- plain Lua interpreter.
return {
  build_info = build_info,
  parse_movie = parse_movie,
  find_series_marker = find_series_marker,
  compute_hash = compute_hash,
  tokenize = tokenize,
  rank = rank,
  metadata_verified = metadata_verified,
  prepare_results = prepare_results,
}
