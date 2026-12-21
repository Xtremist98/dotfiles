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
# Selection states sit between the theme's `selection` (near-background, too
# close to the flat folder color) and `color8` (muted but too bright): 35% of
# the way toward color8. Espressuccin gives #3e3a33 — dark and muted, yet
# clearly separated from the folder fill #29251f. Both tokens resolve in every
# Omarchy theme, so selections follow each theme. Luciole uses `primary` for a
# selected sidebar row / active tab, `primary_container` for a chosen file, and
# `hover` for the row under the pointer; all three use this mix, paired with
# `foreground` for readable text.

# Automatic — used when Luciole's Color Scheme is "auto" (the default).
[colors]
primary = "{{ mix selection color8 35% }}"
on_primary = "{{ foreground }}"
primary_container = "{{ mix selection color8 35% }}"
on_primary_container = "{{ foreground }}"

secondary = "{{ blue }}"
on_secondary = "{{ background }}"
secondary_container = "{{ mix blue background 25% }}"
on_secondary_container = "{{ blue }}"

tertiary = "{{ magenta }}"
on_tertiary = "{{ background }}"
tertiary_container = "{{ mix magenta background 25% }}"
on_tertiary_container = "{{ magenta }}"

error = "{{ red }}"
on_error = "{{ background }}"
error_container = "{{ mix red background 25% }}"
on_error_container = "{{ red }}"

surface = "{{ background }}"
surface_container_low = "{{ background }}"
surface_container = "{{ background }}"
surface_container_high = "{{ background }}"
surface_container_highest = "{{ background }}"
on_surface = "{{ foreground }}"
on_surface_variant = "{{ muted }}"

outline_variant = "{{ background }}"
hover = "{{ mix selection color8 35% }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"

# Dark — explicit Dark color scheme. Same palette so Luciole always matches
# the active (dark) Omarchy theme.
[dark]
primary = "{{ mix selection color8 35% }}"
on_primary = "{{ foreground }}"
primary_container = "{{ mix selection color8 35% }}"
on_primary_container = "{{ foreground }}"

secondary = "{{ blue }}"
on_secondary = "{{ background }}"
secondary_container = "{{ mix blue background 25% }}"
on_secondary_container = "{{ blue }}"

tertiary = "{{ magenta }}"
on_tertiary = "{{ background }}"
tertiary_container = "{{ mix magenta background 25% }}"
on_tertiary_container = "{{ magenta }}"

error = "{{ red }}"
on_error = "{{ background }}"
error_container = "{{ mix red background 25% }}"
on_error_container = "{{ red }}"

surface = "{{ background }}"
surface_container_low = "{{ background }}"
surface_container = "{{ background }}"
surface_container_high = "{{ background }}"
surface_container_highest = "{{ background }}"
on_surface = "{{ foreground }}"
on_surface_variant = "{{ muted }}"

outline_variant = "{{ background }}"
hover = "{{ mix selection color8 35% }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"

# Light — explicit Light color scheme. Kept identical for consistency with the
# active Omarchy theme; set Luciole to Automatic/Dark to follow themes exactly.
[light]
primary = "{{ mix selection color8 35% }}"
on_primary = "{{ foreground }}"
primary_container = "{{ mix selection color8 35% }}"
on_primary_container = "{{ foreground }}"

secondary = "{{ blue }}"
on_secondary = "{{ background }}"
secondary_container = "{{ mix blue background 25% }}"
on_secondary_container = "{{ blue }}"

tertiary = "{{ magenta }}"
on_tertiary = "{{ background }}"
tertiary_container = "{{ mix magenta background 25% }}"
on_tertiary_container = "{{ magenta }}"

error = "{{ red }}"
on_error = "{{ background }}"
error_container = "{{ mix red background 25% }}"
on_error_container = "{{ red }}"

surface = "{{ background }}"
surface_container_low = "{{ background }}"
surface_container = "{{ background }}"
surface_container_high = "{{ background }}"
surface_container_highest = "{{ background }}"
on_surface = "{{ foreground }}"
on_surface_variant = "{{ muted }}"

outline_variant = "{{ background }}"
hover = "{{ mix selection color8 35% }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"
