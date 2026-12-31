-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Application bindings
hl.unbind("SUPER + SHIFT + B")
o.bind("SUPER + SHIFT + B", "Ladybird", { launch = "ladybird" })
o.bind("SUPER + B", "Browser", { omarchy = "browser" })
hl.unbind("SUPER + M")
hl.bind("SUPER + M", hl.dsp.exec_cmd("mpv --player-operation-mode=pseudo-gui -- "), { description = "Mpv" })
hl.unbind("SUPER + D")
hl.bind("SUPER + D", hl.dsp.exec_cmd("vesktop"), { description = "Vesktop" })
hl.bind("SUPER + Y", hl.dsp.exec_cmd("omarchy launch or focus tui nvtop"), { description = "Nvtop" })
hl.unbind("SUPER + Q")
hl.bind("SUPER + Q", hl.dsp.exec_cmd("qbittorrent"), { description = "Torrent" })
hl.unbind("SUPER + Z")
hl.bind("SUPER + Z", hl.dsp.exec_cmd("flea"), { description = "Files" })
hl.bind("SUPER + E", hl.dsp.exec_cmd("Telegram"), { description = "Telegram" })
hl.unbind("SUPER + A")
hl.bind("SUPER + A", hl.dsp.exec_cmd("omarchy-agent --pick"), { description = "AI-Agent" })

-- Brightness control with arrow keys
hl.bind("SUPER + Up", hl.dsp.exec_cmd("brightnessctl set +1%"))
hl.bind("SUPER + Down", hl.dsp.exec_cmd("brightnessctl set 1%-"))

-- cliamp music player (overrides default SUPER+SHIFT+M "Music")
hl.unbind("SUPER + SHIFT + M")
hl.bind(
	"SUPER + SHIFT + M",
	hl.dsp.exec_cmd("omarchy launch or focus tui cliamp /mnt/media/Music-Audio"),
	{ description = "cliamp" }
)

-- flea --default: begin. Written by `flea --default`; `flea --default off` removes the block whole.
do
  local rebind = o.rebind or function(keys, ...) hl.unbind(keys) o.bind(keys, ...) end
  rebind("SUPER + SHIFT + F", "File manager", { launch = 'flea --gui' })
  rebind("SUPER + ALT + SHIFT + F", "File manager (cwd)", { launch = 'flea --gui "$(omarchy-cmd-terminal-cwd)"' })
end
-- flea --default: end.

-- flea --picker: begin. Written by `flea --picker`; `flea --picker off` removes the block whole.
o.window("com.thisisgm.flea.picker", { tag = "+floating-window" })
-- flea --picker: end.
