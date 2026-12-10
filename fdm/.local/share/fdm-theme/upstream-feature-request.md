# FDM upstream theme request

- Submitted: 2026-12-09 15:42 PKT
- Channel: official contact form, subject "Feature request"
  (https://www.freedownloadmanager.org/contactus.htm?txtSubj=feature_request)
- Status: awaiting reply; not yet in the public vote list
  (https://www.freedownloadmanager.org/vote.htm)
- FDM: 6.37.0.7199-1 (Arch/Omarchy), bundled Qt 6.12.1

## Message sent

Feature request: Linux — follow the system/desktop color scheme (Qt palette)
in the main window

FDM 6.37.0.7199 on Arch Linux (Omarchy, bundled Qt 6.12.1). FDM's main
window is QML with a fixed built-in palette (Theme_V2), so on Linux it
ignores the system Qt palette / KDE color scheme and tools like
qtengine/qt6ct. On a themed desktop it's the only app that doesn't match.
The only workaround is patching the compiled QML theme cache, which breaks
with every update.

Please add Linux desktop theme integration:
- derive the QML palette from QPalette / the platform theme (KDE color
  scheme, qtengine), or
- support external theme tokens (JSON/INI file or env var) so a theme can
  supply colors without patching binaries.
- Ideally also follow the system UI font (currently hardcoded IBM Plex Sans).

This is a small change to the existing palette layer and would let FDM fit
into Linux desktops out of the box. Related forum threads: "Theme support"
(2017, viewtopic.php?t=17607) and "Dark theme switcher in the main menu"
(2020, viewtopic.php?t=18349).
