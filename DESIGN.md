# GooseOS design brief: "Flock Command" terminal

A military command-terminal desktop (phosphor text on black, bracketed labels, status codes) that keeps the GooseOS identity:
callsign `GOOSE-01`, the ASCII goose emblem, and the orange, pink and teal gradient.
Three mockup screens exist in the design (Desktop, Launcher, Lock screen); this file describes them.
The design is a mockup in HTML. Build it with native tools (Hyprland, Quickshell, hyprlock, tuigreet, kitty, mako),
and do not copy the HTML.

## Tokens

| Token | Value | Use |
|---|---|---|
| bg | `#05080a` | screen background |
| panel | `#070d0d` | window and panel fill |
| accent | `#ffb000` (amber) | main text and highlights. Alternatives to offer: `#33ff77` green, `#2ee6c5` teal, `#ff8a1f` orange |
| dim | `#af7a03` (accent at 68% over bg) | secondary text, labels |
| line | `#503a07` (accent at 30% over bg) | borders, dividers, empty bar segments |
| ok | `#2ee6c5` | `[OK]`, "open", link up, battery |
| warn | `#ff4fa3` | `[!!]`, muted, closed |
| gradient | `#ff8a1f -> #ff4fa3 -> #2ee6c5` at 135deg | focused-window border, emblem fill, launcher and lock-box borders |
| glow | accent at 40% alpha | soft text glow (not required) |

Keep one accent variable so the colour can be swapped in one place.
Dim text must stay readable (about 4.5:1 on the panel).

Typography: **IBM 3270** (`3270 Nerd Font Mono`; `3270 Nerd Font Propo` for proportional UI text), the system default via fontconfig.
It only has a Regular weight. It renders smaller than JetBrains Mono, so sizes are bumped: body 15px, labels 13px, UPPERCASE, letter-spacing about 0.1em. Clock 60px bold. Square corners everywhere (rounding 0).

Labels are bracketed and uppercase, e.g. `[ TERMINAL ]`, `[ AUDIO // LEVELS ]`. Status tags are `[OK]` / `[!!]`.
Bars are segmented blocks (8px segments, 3px gaps), not smooth sliders.

## Screen 1: Desktop

**Bar** (32px tall, top, full width, panel fill, 1px line border below)
- Left: workspace chips `01 02 03 04 05`. The active one is a solid accent block with dark text. Others are dim; empty ones are `line` colour. Click switches workspace.
- Centre: `GOOSE-01 // FLOCK COMMAND`, bold, letter-spacing 0.22em, centred on the screen.
- Right, separated by thin `|` dividers: `CPU 23%`, `MEM 41%`, `VOL 64%`, `BAT 87% +`, `22:52Z  SAT 12 DEC`.
  Values in `ok` teal, the clock bold accent. `VOL` toggles the audio panel. Battery shows `+` when charging.
- One bar per monitor.

**Windows** (Hyprland tiling): gap 10px between windows and screen edge.
Focused window: 2px gradient border plus a teal glow (shadow, range ~24, colour `0x4D2EE6C5`).
Unfocused: 1px `line` border. Each window has a 24px title strip in the mockup: `[ TERMINAL ]  goose@gooseos:~/ops` on the left, `WS01 · 0x2A` on the right.
Native windows can't draw that strip, so skip it, or use a window-title overlay only if it is simple.
The terminal (kitty): bg `panel`, foreground `accent`, with ANSI colours mapped to the tokens
(green/cyan to `ok`, magenta/red to `warn`, yellow/orange to accent).

**Audio panel** (dropdown under the bar, top-right, 340px wide)
- 1px accent border and a soft glow. Header `[ AUDIO // LEVELS ]` and `ESC TO CLOSE`.
- Sections: OUTPUT (device name, percent, segmented bar, MUTE button, device list with the active one inverted), INPUT (mic name, `MUTED` in warn colour, `PTT: MOUSE 4` hint), APPLICATIONS (name, bar, percent).
- Existing implementation: `AudioPanel.qml`, `VolumeRow.qml`, `DeviceRow.qml`. Restyle them to these tokens and swap the slider for segmented bars (keep click and drag to set volume).
- Esc and click-away close it (HyprlandFocusGrab).

**Flock status** window (emblem + system info) is mock content. Only build it if the user asks.
It shows the ASCII goose (`nixos/goose-art.txt`, first 29 lines) in the gradient on the left, with key/value lines on the right
(callsign, host, operator, clearance, link, VPN, uptime, lock status, and `G O O S E   O S`).

## Screen 2: Launcher (Quickshell)

Centered, 680px wide, about 150px from the top. The background behind it is dimmed to about 78% black.
Gradient 2px border with a teal glow. Title strip `[ LAUNCH // APPLICATIONS ]` plus `NN ENTRIES`.
Search line: teal `>` then the typed text (dim `type to search` when empty) and a block cursor, 18px.
Results (14px): selected row is a solid accent bar with dark bold text and a `> ` prefix; others have a two-space prefix.
Right-aligned category tag per row: `[WEB] [RE] [NET] [COMMS] [DEV] [TERM] [FILES] [SYS]`
(map from desktop-entry categories; fall back to `[APP]`; use `ok`/`warn`/dim for the tag colours as in the mockup).
Footer: `UP/DOWN SELECT   ENTER EXECUTE` and `ESC ABORT`.
Behaviour: arrow keys and Enter, Esc closes, fuzzy match on name, toggled by a Hyprland key bind through Quickshell IPC (`qs ipc call launcher toggle`).
Replaces the `wofi` placeholder (`local menu = ...` in `hyprland.lua`).

## Screen 3: Lock screen (hyprlock) and login (tuigreet)

Lock: black background, vignette optional. Centre column: the goose emblem (gradient), then `G O O S E   O S` (22px, letter-spacing 0.4em),
then a gradient-bordered box titled `[ ACCESS CONTROL ]` / `SESSION LOCKED` containing the time (60px bold), the long date, then the label `OPERATOR goose // ENTER PASSPHRASE`
and the input line (teal `>`, dots, block cursor), and a status line (`[OK] LINK UP · VPN UP`, `LOCKED SINCE 22:41Z`).
Bottom corners: `AUTHORIZED PERSONNEL ONLY // ALL ATTEMPTS LOGGED` and `GOOSE-01 · BAT 87% +`.
- hyprlock config syntax needs checking against the current docs before writing it.
- Rendering the emblem as a PNG (from `goose-art.txt` with a short Pillow script, saved in `assets/`) is the safe route if multi-line labels don't render properly.

Login: a Quickshell greetd greeter (`nixos/greeter/shell.qml`, run in `cage`) copies the lock screen layout
(`LOGIN REQUIRED` instead of `SESSION LOCKED`). tuigreet is kept only as the automatic fallback if it fails.
Keep `goose-art.txt` as `/etc/issue`.

## Hyprland mapping

- `rounding = 0`; `gaps_in = 5`, `gaps_out = 10`; `border_size = 2`.
- `active_border` = the gradient; `inactive_border` = `rgba(503a07ff)`.
- Shadow: `enabled = true`, `range` about 24, `color = 0x4D2EE6C5` (alpha first).
- Blur is optional; the design is opaque.
- Mako notifications: panel fill, 1px `line` border (accent for urgent), accent text, JetBrains Mono, square corners.

## Not to build

- Scanlines and the screen vignette. They are only mockup flavour, and per-pixel overlays on a real desktop cost performance.
- The window title strips and the mock terminal content (`nmap` and `ffuf` output, target board). That is placeholder text.

## Suggested order

1. Branch or commit the current state. 2. Hyprland colours, gaps and rounding. 3. Quickshell bar. 4. Audio panel restyle.
5. Launcher (new). 6. kitty and mako theme. 7. hyprlock (and the emblem PNG). 8. Commit after each step.
Check each step in the VM before moving on.
