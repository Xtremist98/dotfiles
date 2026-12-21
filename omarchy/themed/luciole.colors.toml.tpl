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
# Selection states use the theme's own `selection` color: a dark, nearly
# background-level tone (Espressuccin gives #2e2a24, close to #302C25). Every
# Omarchy theme defines `selection`, so each active theme supplies its own dark
# muted selection automatically, with no hard-coded per-theme values. Luciole
# uses `primary` for a selected sidebar row/active tab, `primary_container` for
# a chosen file, and `hover` for the row under the pointer; all three take
# `selection`, paired with `foreground`, the readable ink in both dark and
# light Omarchy themes.

# Automatic — used when Luciole's Color Scheme is "auto" (the default).
[colors]
primary = "{{ selection }}"
on_primary = "{{ foreground }}"
primary_container = "{{ selection }}"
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
hover = "{{ selection }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"

# Dark — explicit Dark color scheme. Same palette so Luciole always matches
# the active (dark) Omarchy theme.
[dark]
primary = "{{ selection }}"
on_primary = "{{ foreground }}"
primary_container = "{{ selection }}"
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
hover = "{{ selection }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"

# Light — explicit Light color scheme. Kept identical for consistency with the
# active Omarchy theme; set Luciole to Automatic/Dark to follow themes exactly.
[light]
primary = "{{ selection }}"
on_primary = "{{ foreground }}"
primary_container = "{{ selection }}"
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
hover = "{{ selection }}"
on_hover = "{{ foreground }}"
shadow = "#000000"
scrim = "#000000"
