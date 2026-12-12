"""mitmproxy addon: make YouTube serve only AVC/H.264 to Ladybird.

Two layers:
  1. Filter streamingData in youtubei/v1/player JSON responses.
  2. Filter the ytInitialPlayerResponse embedded in watch-page HTML, and inject
     the h264ify codec-check patch so any later player decision also picks AVC.
"""

import json

from mitmproxy import http

PATCH = """<script>
(function () {
  if (window.__ladybird_h264_active) return;
  window.__ladybird_h264_active = true;
  var bad = ['webm', 'vp8', 'vp08', 'vp9', 'vp09', 'av01', 'av99', 'av1'];
  function deny(t) { return typeof t === 'string' && bad.some(function (s) { return t.toLowerCase().indexOf(s) !== -1; }); }

  var proto = (typeof HTMLMediaElement !== 'undefined' && HTMLMediaElement.prototype)
    ? HTMLMediaElement.prototype : Object.getPrototypeOf(document.createElement('video'));
  if (proto && typeof proto.canPlayType === 'function') {
    var orig = proto.canPlayType;
    proto.canPlayType = function (t) { return deny(t) ? '' : orig.call(this, t); };
  }

  [window.MediaSource, window.ManagedMediaSource, window.WebKitMediaSource].forEach(function (C) {
    if (!C || typeof C.isTypeSupported !== 'function') return;
    var orig = C.isTypeSupported;
    C.isTypeSupported = function (t) { return deny(t) ? false : orig.call(this === C ? this : C, t); };
  });

  var mc = (typeof MediaCapabilities !== 'undefined' && MediaCapabilities.prototype &&
            typeof MediaCapabilities.prototype.decodingInfo === 'function')
    ? MediaCapabilities.prototype
    : (navigator.mediaCapabilities || null);
  if (mc && typeof mc.decodingInfo === 'function') {
    var orig = mc.decodingInfo;
    mc.decodingInfo = function (c) {
      if ((c && c.video && deny(c.video.contentType)) || (c && c.audio && deny(c.audio.contentType)))
        return Promise.resolve({ supported: false, smooth: false, powerEfficient: false, configuration: c });
      return orig.call(this, c);
    };
  }
})();
</script>
"""


def allowed(fmt):
    if not isinstance(fmt, dict):
        return False
    mime = fmt.get("mimeType", "")
    return "avc1" in mime or "avc3" in mime or mime.startswith("audio/")


def filter_streaming_data(sd):
    """Return (streamingData, number_of_formats_removed)."""
    if not isinstance(sd, dict):
        return sd, 0
    removed = 0
    for key in ("formats", "adaptiveFormats"):
        formats = sd.get(key)
        if isinstance(formats, list):
            kept = [fmt for fmt in formats if allowed(fmt)]
            removed += len(formats) - len(kept)
            sd[key] = kept
    return sd, removed


def object_end(s, start):
    """Index just past the JSON object beginning at start, ignoring braces in strings."""
    depth = 0
    in_string = False
    escaped = False
    for i in range(start, len(s)):
        c = s[i]
        if in_string:
            if escaped:
                escaped = False
            elif c == "\\":
                escaped = True
            elif c == '"':
                in_string = False
            continue
        if c == '"':
            in_string = True
        elif c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i + 1
    return None


def filter_html(text):
    """Filter every "streamingData":{...} object embedded in the page."""
    removed = 0
    pos = 0
    while True:
        idx = text.find('"streamingData"', pos)
        if idx < 0:
            break
        colon = text.find(":", idx + len('"streamingData"'))
        if colon < 0:
            break
        start = colon + 1
        while start < len(text) and text[start].isspace():
            start += 1
        if start >= len(text) or text[start] != "{":
            pos = idx + 1
            continue
        end = object_end(text, start)
        if end is None:
            pos = idx + 1
            continue
        try:
            sd = json.loads(text[start:end])
        except ValueError:
            pos = idx + 1
            continue
        sd, n = filter_streaming_data(sd)
        if n:
            replacement = json.dumps(sd, separators=(",", ":"))
            text = text[:start] + replacement + text[end:]
            removed += n
            pos = start + len(replacement)
        else:
            pos = end
    return text, removed


def response(flow: http.HTTPFlow) -> None:
    response = flow.response
    if response is None or not response.content:
        return
    host = flow.request.host.lower()
    if not (host == "youtube.com" or host.endswith(".youtube.com")):
        return

    content_type = response.headers.get("Content-Type", "")
    if "text/html" in content_type:
        for header in ("Content-Security-Policy", "Content-Security-Policy-Report-Only"):
            response.headers.pop(header, None)
        try:
            text = response.content.decode("utf-8")
        except UnicodeDecodeError:
            return
        text, removed = filter_html(text)
        if "</head>" in text:
            text = text.replace("</head>", PATCH + "</head>", 1)
        elif "<head>" in text:
            text = text.replace("<head>", "<head>" + PATCH, 1)
        else:
            text = PATCH + text
        response.content = text.encode("utf-8")
        print(f"[yt-h264] HTML: removed {removed} non-AVC formats, injected patch", flush=True)
        return

    if "/youtubei/v1/player" in flow.request.path:
        try:
            data = json.loads(response.content)
        except (ValueError, UnicodeDecodeError):
            return
        sd, removed = filter_streaming_data(data.get("streamingData"))
        if removed:
            data["streamingData"] = sd
            response.content = json.dumps(data, separators=(",", ":")).encode()
            print(f"[yt-h264] player API: removed {removed} non-AVC formats", flush=True)
