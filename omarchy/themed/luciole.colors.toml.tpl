# Luciole palette generator for Omarchy.
#
# Omarchy renders this template on every theme switch from the active theme's
# colors.toml. The result is staged as `luciole.colors.toml` in the current
# theme directory; the theme-set hook `65-luciole-theme` copies it to
# ~/.config/luciole/colors.toml, which is the file Luciole watches.
#
# Available tokens come from `omarchy-theme-color --all`, plus
# `{{ mix <key-a> <key-b> <percent>% }}` and its _strip/_rgb variants.
# Flat surfaces: every surface role is the theme's single `background` color,
# so the tab bar, search field, menus, dialogs and sidebar all share one tone —
# matching the flat design of themes like Espressuccin. No per-surface mixes.
#
# Selection is flat and muted, matching the active sidebar row and toolbar
# button. Luciole fills a chosen file's whole cell (not only the folder shape),
# so the fill is the same dark accent tint as `primary` (22% accent over the
# flat background, Espressuccin #393c2b) with normal cream ink via
# `on_primary_container` — no bright accent block and no green label.
# `secondary` matches the selection fill (#393c2b) so keyboard focus rings and
# focused selections use the same muted tone instead of an accent-green outline,
# with cream ink via `on_secondary`; `secondary_container` is a slightly darker
# accent tint (#313224) for focused menu rows. Hover is the subtler 15% tint (#2f3023). Destructive actions never use a pink accent
# block: `error` is a muted warm grey (#6c6557) for resting destructive menu
# labels and destructive button fill, while `error_container` is the selection
# fill (#393c2b) for hovered/focused destructive rows; labels stay cream ink.

# Automatic — used when Luciole's Color Scheme is "auto" (the default).
[colors]
primary = "{{ mix background accent 22% }}"
on_primary = "{{ foreground }}"
primary_container = "{{ mix background accent 22% }}"
on_primary_container = "{{ foreground }}"

secondary = "{{ mix background accent 22% }}"
on_secondary = "{{ foreground }}"
secondary_container = "{{ mix background accent 16% }}"
on_secondary_container = "{{ foreground }}"

tertiary = "{{ magenta }}"
on_tertiary = "{{ background }}"
tertiary_container = "{{ mix magenta background 25% }}"
on_tertiary_container = "{{ magenta }}"

error = "{{ mix background foreground 45% }}"
on_error = "{{ foreground }}"
error_container = "{{ mix background accent 22% }}"
on_error_container = "{{ foreground }}"

surface = "{{ background }}"
surface_container_low = "{{ background }}"
surface_container = "{{ background }}"
surface_container_high = "{{ background }}"
surface_container_highest = "{{ background }}"
on_surface = "{{ foreground }}"
on_surface_variant = "{{ muted }}"

outline_variant = "{{ background }}"
hover = "{{ mix background accent 15% }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"

# Dark — explicit Dark color scheme. Same palette so Luciole always matches
# the active (dark) Omarchy theme.
[dark]
primary = "{{ mix background accent 22% }}"
on_primary = "{{ foreground }}"
primary_container = "{{ mix background accent 22% }}"
on_primary_container = "{{ foreground }}"

secondary = "{{ mix background accent 22% }}"
on_secondary = "{{ foreground }}"
secondary_container = "{{ mix background accent 16% }}"
on_secondary_container = "{{ foreground }}"

tertiary = "{{ magenta }}"
on_tertiary = "{{ background }}"
tertiary_container = "{{ mix magenta background 25% }}"
on_tertiary_container = "{{ magenta }}"

error = "{{ mix background foreground 45% }}"
on_error = "{{ foreground }}"
error_container = "{{ mix background accent 22% }}"
on_error_container = "{{ foreground }}"

surface = "{{ background }}"
surface_container_low = "{{ background }}"
surface_container = "{{ background }}"
surface_container_high = "{{ background }}"
surface_container_highest = "{{ background }}"
on_surface = "{{ foreground }}"
on_surface_variant = "{{ muted }}"

outline_variant = "{{ background }}"
hover = "{{ mix background accent 15% }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"

# Light — explicit Light color scheme. Kept identical for consistency with the
# active Omarchy theme; set Luciole to Automatic/Dark to follow themes exactly.
[light]
primary = "{{ mix background accent 22% }}"
on_primary = "{{ foreground }}"
primary_container = "{{ mix background accent 22% }}"
on_primary_container = "{{ foreground }}"

secondary = "{{ mix background accent 22% }}"
on_secondary = "{{ foreground }}"
secondary_container = "{{ mix background accent 16% }}"
on_secondary_container = "{{ foreground }}"

tertiary = "{{ magenta }}"
on_tertiary = "{{ background }}"
tertiary_container = "{{ mix magenta background 25% }}"
on_tertiary_container = "{{ magenta }}"

error = "{{ mix background foreground 45% }}"
on_error = "{{ foreground }}"
error_container = "{{ mix background accent 22% }}"
on_error_container = "{{ foreground }}"

surface = "{{ background }}"
surface_container_low = "{{ background }}"
surface_container = "{{ background }}"
surface_container_high = "{{ background }}"
surface_container_highest = "{{ background }}"
on_surface = "{{ foreground }}"
on_surface_variant = "{{ muted }}"

outline_variant = "{{ background }}"
hover = "{{ mix background accent 15% }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"
