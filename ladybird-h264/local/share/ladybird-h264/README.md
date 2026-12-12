# Ladybird → YouTube H.264 (method 3, applied)

Launch Ladybird with the wrapper (or the "Ladybird (H.264 / YouTube)" app from the launcher):

    ~/.local/bin/ladybird-h264 [url]

The wrapper starts `mitmdump` on 127.0.0.1:8080 if needed, loads `yt-h264.py`,
and launches Ladybird with proxy + CA environment variables. Plain
`/usr/bin/ladybird` still works without the proxy.

## What the addon does

- strips `vp8`/`vp9`/`av01` video formats from `youtubei/v1/player` responses;
- strips them from the `ytInitialPlayerResponse` embedded in YouTube watch-page
  HTML (YouTube often sends the format list there instead of via the API);
- injects the h264ify codec-check patch (`canPlayType`, `MediaSource.isTypeSupported`,
  `MediaCapabilities.decodingInfo`) and drops YouTube's CSP headers so it runs;
- logs each rewrite to `mitmdump.log` as `[yt-h264] ...`.

## Files

- `yt-h264.py` — the addon.
- `mitmproxy/` — dedicated mitmproxy confdir and generated CA.
- `ca-bundle.crt` — system CA bundle + mitmproxy CA (passed to Ladybird via
  `SSL_CERT_FILE`).
- `mitmdump.log`, `mitmdump.pid` — proxy log and PID.
- System trust anchor: `/etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt`
  (added with `update-ca-trust`, so all apps trust the local CA).

## Verify

Open a video via the wrapper, right-click → "Stats for nerds". Codec should be
`avc1`. Watch rewrites with:

    grep -a 'yt-h264' ~/.local/share/ladybird-h264/mitmdump.log

## Manage

    pkill -f 'mitmdump --set confdir=.*ladybird-h264'   # stop the proxy
    tail -f ~/.local/share/ladybird-h264/mitmdump.log    # watch traffic

## Optional: make this the default browser

    xdg-mime default ladybird-h264.desktop x-scheme-handler/http x-scheme-handler/https

## To remove later

    sudo rm /etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt
    sudo update-ca-trust extract
    rm -rf ~/.local/share/ladybird-h264 ~/.local/bin/ladybird-h264 \
           ~/.local/share/applications/ladybird-h264.desktop
