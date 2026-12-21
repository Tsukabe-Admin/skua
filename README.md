<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo/skua-logo-dark.svg">
    <img src="assets/logo/skua-logo-light.svg" alt="Skua" width="320">
  </picture>
</h1>

A clean top bar for the [niri](https://github.com/YaLTeR/niri) and [Hyprland](https://hypr.land)
desktops, in two looks you can switch between while it runs. **Pills** puts everything in small
floating rounded "pills". **Frame** draws a border around the whole screen, with the bar as its top
edge and the popups as drawers that grow out of it. Both can follow your wallpaper's colors.

**Pills**: floating pills, and each popup is a card under its pill (here the calendar, under the
clock).

![Pills: floating pills over the wallpaper, with the calendar card open under the clock](screenshots/classic.png)

**Frame**: a border around the whole screen with rounded inner corners. The launcher grows out of
the top edge, and the brightness pop-up out of the bottom one.

![Frame: a dark border around the screen, the launcher hanging from its top edge and the brightness tab in its bottom edge](screenshots/frame.png)

The pills up close:

![the three groups of pills: launcher, workspaces and window title; clock, weather and music; updates, CPU and memory, the ASCII animation, volume, tools and the system buttons](screenshots/bar.png)

(The pictures were taken from a fresh copy on a 1600x900 screen, with the network, microphone,
keyboard-layout and battery pills hidden to save room; the weather, the update count and the music
are stand-ins.)

## What you get

- Workspaces (scroll over them to switch; on Hyprland an open scratchpad shows as one more chip) and the
  name of the window you're using
- An app launcher built into the bar: apps, open windows, a calculator, clipboard history and
  power actions, in a card that drops out of the launcher pill
- Quick settings: Wi-Fi (pick a network, type its password), Bluetooth (find, pair, connect and forget
  devices), Do Not Disturb, night light, keep awake, microphone mute, the sound output and input, screen
  brightness, sound volume and microphone input volume sliders, and power profile
- Notifications: pop-ups in the top-right corner, and every notification kept under the bell, with
  Do Not Disturb — the bar is your notification daemon, so swaync, mako or dunst are not needed
- A month calendar and a five-day weather forecast under the clock and weather pills
- A small volume or brightness pop-up whenever the volume or screen brightness changes
- Date, time and current weather (condition icon + temperature, no API key needed)
- What's playing, with an expanded media player card (album art, track progress/seek bar, previous /
  play-pause / next, and a player switcher) on left-click, or quick play/pause on right/middle-click
- Pending Arch/Pacman/AUR package updates (`󰏗 <count>`), with a click to update in your terminal
- Active XKB keyboard layout indicator (`󰌌 US`, `JP`, …) from niri or Hyprland, with a click or scroll to switch
- System battery status with charging state and low-battery warnings (hidden on desktops without a battery)
- Microphone input status and mute pill (`󰍬` / `󰍭`) alongside output volume
- CPU and memory at a glance
- Wi-Fi, volume, notifications and a power button
- A system tray with proper right-click menus
- A Tern pill that shows how many Tern windows are open, and opens a terminal tab in one — or a new
  window when none is open (only if you use Tern)
- A wallpaper picker and colour controls, in the same window as the layout editor
- Two looks, Pills and Frame, switched from the same window or with a key (see
  [Looks](#looks))
- An optional little desktop pet — needs the tern-poke plugin for Tern (not released yet)

## Set it up

You'll need [Quickshell](https://quickshell.org) 0.3 or newer, [niri](https://github.com/YaLTeR/niri) or
[Hyprland](https://hypr.land) (tested on 0.57 with a Lua config), and the JetBrainsMono Nerd Font.

```bash
git clone https://github.com/Tsukabe-Admin/skua ~/.config/quickshell/skua
quickshell -c skua
```

To start it every time you log in, and to make the settings window float, add this to your niri
config (`~/.config/niri/config.kdl`):

```kdl
spawn-at-startup "quickshell" "-c" "skua"

window-rule {
    match title="^skua settings$"
    open-floating true
}

binds {
    Mod+B repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "settings" "toggle"; }
    Mod+W repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "settings" "wallpaper"; }
    Mod+Space repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "launcher" "toggle"; }
    Mod+V repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "launcher" "clipboard"; }
    Mod+Return repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "tern" "open"; }
    Mod+N repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "bar" "notifications"; }
    Mod+Shift+N repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "notifications" "clear"; }
    Mod+Shift+D repeat=false { spawn "quickshell" "ipc" "-c" "skua" "call" "notifications" "toggleDnd"; }
}
```

Keep the `repeat=false`: niri repeats a bind for as long as its key is held, and a repeated toggle
opens and closes the window many times a second.

(If you already have a `binds { }` block, put those lines inside it instead. Other things a key can call:
`launcher power`, `launcher close`, `bar calendar`, `bar media`, `bar quickSettings`, `bar notifications`,
`bar overflow`, `bar close`, `bar cycleLook`, `bar cycleStyle`, `settings look`, `settings ascii`, `notifications clear`,
`notifications toggleDnd`, `tern open`, and `bar plugin <id>` for a [plugin](#plugins)'s view.)

Each call prints one line: `ok`, or `refused:` and the reason when it did nothing (`tern open`
without Tern, `bar media` with no player, `bar overflow` where every pill has room, a popup asked
for under a fullscreen window). `bar cycleLook`
prints the look it switched to, and `bar cycleStyle` the style. `quickshell ipc call` exits 0 either
way, so a script reads that line.

The bar is also your notification daemon: take swaync, mako or dunst out of your autostart. While one
of them runs, the bar logs two warnings about it and takes over the moment it exits.

Edit any file and the bar updates on the spot. Your own settings are saved in
`~/.config/skua/`, never inside this folder, so `git pull` is always safe.

### On Hyprland

Add this to your Hyprland config (`~/.config/hypr/hyprland.lua`; Hyprland 0.57 reads only Lua
configs):

```lua
hl.on("hyprland.start", function() hl.exec_cmd("quickshell -c skua") end)
hl.window_rule({ match = { title = "^skua settings$" }, float = true })
hl.bind("SUPER + B", hl.dsp.exec_cmd("quickshell ipc -c skua call settings toggle"))
hl.bind("SUPER + W", hl.dsp.exec_cmd("quickshell ipc -c skua call settings wallpaper"))
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("quickshell ipc -c skua call launcher toggle"))
hl.bind("SUPER + V", hl.dsp.exec_cmd("quickshell ipc -c skua call launcher clipboard"))
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd("quickshell ipc -c skua call tern open"))
hl.bind("SUPER + N", hl.dsp.exec_cmd("quickshell ipc -c skua call bar notifications"))
hl.bind("SUPER + SHIFT + N", hl.dsp.exec_cmd("quickshell ipc -c skua call notifications clear"))
hl.bind("SUPER + SHIFT + D", hl.dsp.exec_cmd("quickshell ipc -c skua call notifications toggleDnd"))
```

On Hyprland 0.55 or 0.56 with a `hyprland.conf`, write the same lines in that file's syntax
(`exec-once`, `windowrule`, `bind`); the bar sends Hyprland its old-style commands there. That
combination was not tested.

Hyprland does not repeat a bind while its key is held unless you ask it to, so nothing like niri's
`repeat=false` is needed. The launcher card asks for its own blur (ext-background-effect), so no
layer rule is needed either. On Hyprland, Lock uses `hyprlock` and Log out uses `hyprshutdown` when
they are installed. The `?` button and the launch animation are niri only. Hyprland fades in the
launcher, the right-click menus and, in the Pills look, the card under a pill with its own
`fadeLayersIn` animation; if they feel slow to appear, that is the one to make faster.

### Other programs it uses

Each one is only needed for the part it powers; the rest of the bar works without it.

| Program | Used for |
|---|---|
| `awww` (and its `awww-daemon`) | setting the wallpaper (Wallpaper tab) |
| `matugen` (tested with 4.2.0), `sha256sum` | colours taken from the wallpaper and saved picks (the built-in themes don't need them) |
| `swaylock` | Lock and Suspend (without it `loginctl lock-session` is sent instead, which only locks if a screen locker is listening for it) |
| `brightnessctl`, `/sys/class/backlight` | the screen brightness slider in quick settings and the brightness OSD (hidden when no backlight device exists) |
| `checkupdates` (`pacman-contrib`), `paru` or `yay` | the package updates pill (hidden when 0 updates are pending or `pacman` is absent); a click runs the upgrade with `paru`, `yay` or `sudo pacman -Syu` |
| a terminal: `$TERMINAL`, else the first of `xdg-terminal-exec`, `kitty`, `foot`, `alacritty`, `ghostty`, `wezterm` | the upgrade started from the updates pill (without one the click does nothing), and launcher entries that run in a terminal |
| `systemd` (`systemctl`, `loginctl`, `busctl`, `udevadm`) | Suspend, Reboot and Power off; Lock when swaylock is missing; finding the power-profile service; backlight uevents |
| `power-profiles-daemon`, UPower | the power profile switch; the system battery pill (hidden on desktops without a battery) |
| BlueZ | the Bluetooth tile; finding, pairing, connecting and forgetting devices |
| Rust (`cargo`), once, to build `tools/skua-helper` | picking wallpaper pixels and extra swatches; night light; clipboard history and copying calculator answers; pairing devices that ask for a PIN, a passkey or a number check (see **Night light**, **Launcher** and **Bluetooth** below); the network pill without a script run every 4 s |
| `blueman` (optional) | the "Bluetooth settings" button |
| NetworkManager | the Wi-Fi tile and the list of Wi-Fi networks; `nm-connection-editor` for networks that need more than a password |
| `pavucontrol`, PipeWire | right-click on volume or microphone; the volume and microphone pills and quick-settings controls, choosing the sound output and input |
| `ip` (iproute2), `nm-connection-editor`, `nmcli` or `iwgetid` | the network pill without skua-helper (it reads "Offline" without `ip`); right-click on network; the Wi-Fi name without skua-helper or NetworkManager |
| `tern` | the Tern pill — it hides itself when `tern` isn't on your PATH or in `~/.local/bin` |
| tern-poke (a Tern plugin, not released yet; its engine runs on `python3`) | the PokeToken pill and the desktop pet — both stay hidden without it |

## Looks

A look is how the bar sits on the screen; the colours are a separate choice (see the next section).
Pick one in the settings window's **Look** tab (`quickshell ipc -c skua call settings look` opens
it), or switch to the other one with `quickshell ipc -c skua call bar cycleLook`, which you can
bind to a key. The change applies at once, on every screen, and is saved in
`~/.config/skua/bar.json`.

- **Pills** (the default): floating pills under an 8 px gap, with each popup as a card under
  its pill; Esc or a click outside closes one.
- **Frame**: a border around the whole screen. The bar is its top edge. The calendar, media,
  quick settings and notification popups, and the launcher, become drawers that grow out of that
  edge under their pill and retract into it; Esc or a click outside closes one. The volume and
  brightness pop-up is a tab in the bottom edge. New notifications appear inside the top-right
  corner. Tray menus and the password and pairing questions are still floating cards.

The Look tab has five settings for Frame, and **Reset Frame** puts them back:

| Setting | Choices | `lookOptions` key in `bar.json` |
|---|---|---|
| Border thickness | 4 to 14 px (8) on the left, right and bottom; the top edge is the bar | `frameThickness` |
| Corner rounding | 8 to 28 px (18) for the screen's inner corners; drawers follow it up to 20 px | `innerRounding` |
| Surface finish | Translucent 92% or Solid Ink | `surfaceFinish`: `"translucent"` or `"solid"` |
| Motion feel | Expressive (a slight bounce on things that slide) or Calm | `motionProfile`: `"expressive"` or `"calm"` |
| Frame depth | Off, Subtle or Medium: a soft shadow the frame casts inwards | `frameDepth`: `"off"`, `"subtle"` or `"medium"` |

```json
"look": "frame",
"lookOptions": { "frameThickness": 8, "innerRounding": 18, "surfaceFinish": "translucent",
                 "motionProfile": "expressive", "frameDepth": "subtle" }
```

### Style

A style is how the tiles, buttons and lists of the drawers and the settings window are drawn. It is
a choice of its own, under the two look cards in the **Look** tab, and it goes with either look:

- **Skua** (the default): flat, with hairlines, and an accent tint on what is on.
- **Tiira**: tiles, buttons and cards stand on their surface, with a light top edge and a shadow
  under them, and sliders and switches run in tracks pressed into it. In Frame, the two groups of
  buttons on the bar get a plate under them.

A style does not change the bar's pills, the popup cards or the frame, nor any Frame setting:
**Reset Frame** leaves it alone. It has no colours of its own either: it takes them from the
wallpaper or the preset, and picks every text colour so that it reads on them.
`quickshell ipc -c skua call bar cycleStyle` switches it; it is saved as `"style": "skua"` or
`"tiira"` in `bar.json`, and a file without that line means Skua.

Things to know:

- The frame takes its thickness from every edge, so windows get that much smaller.
- A fullscreen window covers the bar in both looks. An open popup or the launcher closes when a
  window goes fullscreen, and popups stay shut until it leaves. The launcher and the volume pop-up
  still work over it, as floating cards.
- Frame draws one see-through surface over the whole screen, so anything that moves in the
  bar (the ASCII pill) redraws more than it does in Pills. Measured idle on two monitors:
  about 1.3% of one CPU core against 1.0%.

## Wallpaper and colors

The settings page has four tabs: **Layout** (see [Make it yours](#make-it-yours)), **Look** (see
[Looks](#looks)), **Wallpaper** and **ASCII**.
The Wallpaper tab is a thumbnail grid of your wallpaper folder (`~/Pictures/Wallpapers` until you
pick another with **Change folder…**, a folder picker inside the tab) — search, favourites, shuffle
and automatic rotation — plus a per-screen choice (one image everywhere, or a single screen with
its own), fill mode and edge colour, animated transitions, and the colour controls below.
Wallpapers are drawn by `awww`; the bar starts it when needed and puts your wallpaper back every
time it starts. Until you pick one, the bar leaves your desktop's wallpaper alone.

The tab puts images on screen with `scripts/wallpaper.sh` (it drives `awww`) and does the
recolouring itself. Your choices are saved in `~/.config/skua/wallpaper.json`; the bar is the
only program that reads or writes it.

### Colors from the wallpaper

With "Colours from wallpaper" on (and [matugen](https://github.com/InioX/matugen) installed), the
bar takes its colours from the *All screens* image, using the Material scheme and contrast you
pick. Without a wallpaper or matugen, it keeps its built-in dark blue colours. The bar always uses
the dark variant, whatever the wallpaper. Warning and OK colours stay yellow and green so they keep
their meaning.

Open **Wallpaper → Edit colours** to compare a draft with the current theme. The scheme and
contrast controls live here too. Nothing is written or reloaded until **Apply colours**.
**Cancel** or Esc discards the draft. Choosing a wallpaper in the normal grid still applies it
immediately.

- **Auto** uses Matugen's first ranked colour. Applying Auto clears this picture's pins and sets
  the shared scheme and contrast for unpinned pictures.
- **One** uses a swatch, a six-digit hex value (**Set**) or a pixel as Matugen's source. Click the
  picture, scroll to zoom, drag to pan, or move a pixel at a time with the arrow keys and press
  Enter. **1 px** switches to a 5×5 median for noisy areas.
- **Mix** lets you pick **Main** (focused workspace and controls), **Live** (activity) and
  **Apps** (the clock, the Tern label and secondary accents in app templates). Select a row, then pick a
  colour. **Swap** exchanges it with the row you choose next; **Unpin** follows the scheme.
  The displayed colour can be lighter or darker than the pick for legibility. Monochrome
  temporarily suspends pins. The contrast readout checks the accent against its label, the card,
  the surface and the selection background; it isn't a guarantee about every app or backdrop.

One and Mix are saved by image contents, including their own scheme and contrast. Rotation and
renaming keep your choices; replacing a file with different contents starts on Auto. Only the
*All screens* image determines the colours. Presets leave your saved picks alone.

Rebuild `skua-helper` for original pixels, the extra **More colours** swatches and staged
installation: `cargo install --path tools/skua-helper --root ~/.local --locked`. The picker
reads JPEG, PNG, GIF and WebP (first frame, up to 64 megapixels). Matugen's swatches and
typed colours work without the helper.

App templates in `~/.config/matugen/config.toml` follow the same theme. On Apply and when
restoring saved picks, the helper first renders simple input/output file templates in a private
folder. A failed render leaves the previous colours in place. Configs with custom commands or
other options, and installations without the helper, use Matugen's normal direct renderer.

### Built-in themes

Turn "Colours from wallpaper" off and the bar is painted from one of ten presets — Catppuccin
Mocha, Tokyo Night, Nord, Gruvbox Dark, Dracula, Rosé Pine, Everforest Dark, Kanagawa Wave, One
Dark, Solarized Dark — listed in `themes/presets.json`. They don't need matugen. Changing the
wallpaper then leaves the colours alone. If matugen is installed, your matugen templates follow
the preset too: a preset has thirteen colours, and every other Material role a template may ask
for is one of them or a mix of two (shadow and scrim are black).

### Recolour your other apps

After every recolour, the bar runs `~/.config/skua/theme-hook.sh` if it exists and is
executable, as `theme-hook.sh <colors.json> <label>`. `colors.json` holds every Material colour
role in matugen's format (`.colors.primary.default.color`, …), and `<label>` is the theme's name
or the wallpaper's file name. Use it to reload apps that don't notice new colours on their own,
for example `pkill -SIGUSR1 kitty`. The hook gets 30 seconds: one still running then is stopped,
together with the programs it started, and the Wallpaper tab says so. The next recolour waits for
the hook, so one that never ended would hold every later recolour back.

### Using your own matugen setup instead

If you'd rather run matugen yourself (from another wallpaper tool), add this to
`~/.config/matugen/config.toml` and don't use the Wallpaper tab's colour switch:

```toml
[templates.skua]
input_path = "~/.config/quickshell/skua/matugen/palette.json"
output_path = "~/.local/state/skua/palette.json"
```

The bar watches that file and fades to the new colours. To change which Material You colour feeds
which part of the bar, edit `matugen/palette.json`.

## Make it yours

- **Sizes and the fallback colors:** the colours are in `singletons/Theme.qml`; the sizes of each look
  (bar height, margins, radii, spacing) are in `singletons/Looks.qml`.
- **Crowded rows:** in Pills a row with four or more visible pills merges into one continuous
  island (`pillMergeThreshold` in `singletons/Looks.qml`). Set it to 5 to keep more capsules separate.
- **Rearrange the bar:** open the settings page — the gear in the tools pill, a right-click on the
  launcher, or Mod+B — then drag a pill to another group or click it to show/hide it. A pill that is
  switched on but not on the bar right now says why after its name ("No player", "No battery",
  "Not set up"). When the pills need more room than a screen has, no group is drawn over another:
  the window title and the media title are cut short first, and the window title goes when there
  is no room for a few letters of it; then pills are left out, those nearest the middle of the bar
  first, and a **+2** pill in the right group says how many. Click it for a card that holds
  them: they work there as they do on the bar, and what one of them opens (the calendar, a
  plugin's view) opens under the **+2** pill. `quickshell ipc -c skua call bar overflow` opens the
  card from a key. In the card Tab (or an arrow key) goes from pill to pill, Space or Enter clicks,
  the Menu key or Shift+F10 right-clicks, and `+` and `-` do what the wheel does. Right-click the
  **+2** pill for this tab, where they are marked "No room". The pills at the two ends of the bar
  stay longest, so the order here decides what goes. **Reset layout** also shows every hidden pill
  again, so it asks for a second click. In the settings window Tab moves through the controls, Space or Enter presses one, and
  Left and Right move a slider. Every change
  lands in `~/.config/skua/bar.json`, and the page applies to all screens at once. Right-clicking the Tern pill
  still hops it straight to the next group. Any other key can call the same thing:
  `quickshell ipc -c skua call settings toggle` (also `open` / `close`). You can edit `bar.json` by
  hand too (restart the bar afterwards). If the edit leaves it invalid, the bar starts with the default
  layout, says so in its log, and keeps your text in `bar.json.bad` instead of losing it.
- **Wallpaper:** Mod+W, or the wallpaper button in the tools pill, opens the settings page straight
  on its Wallpaper tab — `quickshell ipc -c skua call settings wallpaper` does the same, and
  pressing it again closes the page (or, when the page is open on another workspace, goes to it).
- **Album art:** the media popup only loads local cover art (`file:`, `image:`, `data:image`), because a
  remote `https` cover is a tracking pixel the player controls. Start the bar with `SKUA_REMOTE_ART=1`
  to allow it.
- **Launch animation:** there's a fancy "grow into a new window" effect. It's off by default. Turn it
  on with `morphEnabled` in `singletons/BarConfig.qml`, but don't run it in a loop.
- **Keybinding cheat sheet:** the `?` button in the tools pill shows niri's built-in hotkey overlay
  (niri only).
- **Launcher:** click the launcher pill (or Mod+Space). Type to search apps and open windows; type
  a sum like `2*(3+4)` to see the answer (Enter copies it; whole numbers are exact up to
  9,007,199,254,740,991, anything larger or with a fraction is shown to 10 significant digits); start
  with `;` to search clipboard history: the last 500 texts and images you copied, kept by Skua's
  helper program in `~/.local/state/skua/clipboard` (readable only by you). Passwords a password
  manager marks secret are left out, and an existing cliphist history is imported the first time.
  Shift+Delete removes the selected entry; the last rows pause the history or clear it (clearing
  asks for a second Enter).
  Up/Down pick, Enter opens, Esc clears and then closes. Apps you open often move to the top (counts
  in `~/.local/state/skua/launcher.json`). The ⏻ button opens the power actions; Log out, Reboot and
  Power off need a second Enter (or click) within 3 seconds. Holding Enter down does not count, and
  moving the selection or typing cancels it.
- **Quick settings:** the sliders button in the right-hand pill. While it is open it has the
  keyboard: Tab moves through the tiles, sliders and rows, Space or Enter presses one, Left
  and Right move a slider, Delete is a row's **Forget**, Esc closes it. **Calendar:** click the
  clock.
- **Wi-Fi:** in quick settings, the networks around are listed while the card is open (the radio only
  scans then). Click one to connect; one that needs a password asks for it in a small window under the
  bar (**Show** reveals what you typed), and asks again if it was wrong. Click the connected one to
  disconnect; point at a saved one for **Forget**, which asks for a second click. A network that needs
  more than a password (a company or school login) says "Needs settings" and opens
  `nm-connection-editor` (without it, the row says "Needs nm-connection-editor").
- **Sound output and input:** with more than one speaker, headset or HDMI output (or microphone),
  quick settings lists them; click one to make it the one in use.
- **Keep awake:** the coffee tile in quick settings stops the screen from dimming, locking or sleeping
  on its own. A coffee cup in the right-hand pill shows it is on (click it to turn it off), and it is
  off again after a restart of the bar.
- **Night light:** the moon tile in quick settings warms every screen to 4000 K through Skua's helper
  program, using the compositor's gamma control (niri and Hyprland both have it). Only one program
  can set a screen's colours at a time: if wlsunset or gammastep starts at login, remove it, or the
  tile says "No gamma control". hyprsunset would tint on top of night light instead: turn it off.
- **Notifications:** new ones pop up in the top-right corner of the focused screen. One stays as long
  as its app asks, else 6 seconds (3 for low-priority ones); critical ones stay until you close them,
  and the pointer over one keeps it up. Click one for its app's default action, × to dismiss it. The
  bell (or Mod+N) opens every notification still kept, the newest 50, with **Do not disturb** and
  **Clear all**; a right-click on the bell toggles Do Not Disturb, which keeps everything but critical
  notifications off the screen and is saved in `bar.json`. Text arrives as plain text: links and
  pictures inside a message are not shown, and an app's picture is shown only when it is a local file
  or icon.
- **Bluetooth:** in quick settings, **Find devices** searches for a minute (or until you close the card
  or press **Stop**). Put the device in pairing mode and click it in the list: it is paired, trusted and
  connected. Click a paired device to connect or disconnect it; point at it for **Forget**, which asks
  for a second click. Devices that need no code (headphones, speakers, mice, game controllers) pair
  as they are. For the ones that ask for a PIN, a passkey or "does the device show this number?",
  install Skua's helper program once and restart the bar:

  ```bash
  cargo install --path tools/skua-helper --root ~/.local    # puts skua-helper in ~/.local/bin
  ```

  The bar then shows each question in a small window under the bar (on its own, too, when a device
  asks to pair or connect while the card is closed). Nothing is accepted without your click or the
  code you type. While the bar runs, the helper is your computer's Bluetooth pairing agent, and BlueZ
  keeps the adapter pairable; it is never made discoverable. `~/.local/bin` has to be on the `PATH`
  the bar starts with. After a `git pull` that changes the helper, run the same command again; the
  Bluetooth list says when the installed one is older. See `tools/skua-helper/README.md`.
- **Your IP stays hidden:** the network pill shows only the Wi-Fi name until you click it; click
  again to hide the IP. The choice is the file `~/.local/state/skua/show_ip`. With skua-helper
  installed the pill changes the moment the network does; without it, the bar runs
  `scripts/network-status.sh` every 4 s instead.
- **Weather lookup:** the weather pill is on by default and asks a geolocation service
  (`ipwho.is`, or `wttr.in`) where you are, then fetches the forecast from Open-Meteo — no API
  key, but your IP is sent. Set `SKUA_WEATHER_LOCATION="City"` or
  `SKUA_WEATHER_COORDS="lat,lon"` in the bar's environment to skip the IP lookup.
- **Weather units:** open the forecast (click the weather or clock pill) and tap °C / °F. The
  choice is saved in `bar.json` (`weatherFahrenheit`); it re-formats the cached numbers, so no new
  fetch is needed.
- **Environment variables:** settings and generated files follow `XDG_CONFIG_HOME` and
  `XDG_STATE_HOME`; the folders named in this README are the defaults. `TERMINAL` chooses the
  terminal. For trying things without the real hardware or network: `SKUA_BATTERY_MOCK="85:charging"`,
  `SKUA_BACKLIGHT_DIR` (a folder to use instead of `/sys/class/backlight`),
  `SKUA_UPDATES_MOCK=<count>`, `SKUA_CHECKUPDATES_CMD`, `SKUA_WEATHER_MOCK=<json>`, and the
  weather lookup's servers: `SKUA_WEATHER_METEO_URL`, `SKUA_WEATHER_WTTR_BASE`,
  `SKUA_WEATHER_GEO_URL`, `SKUA_WEATHER_GEOCODE_URL`.
- **Tray menus** close on Esc or a click anywhere else. Up and Down move over the entries, Enter
  chooses one. A submenu opens in place, with a **Back** row at its top: Right goes in; Left, Esc
  or Enter on the Back row goes back one level.
- **ASCII animations:** the settings window's **ASCII** tab (right-click the ASCII pill, or
  `quickshell ipc -c skua call settings ascii`) picks a look, colour, speed, size and brightness for
  an animated ASCII wallpaper and renders it to a GIF that `awww` plays (about 15–45 s; saved in
  `<wallpaper folder>/ascii/`). The same tab sets the bar pill's piece, colour and speed, which apply
  at once; left-click the pill for the next piece. Choices are saved in `~/.config/skua/ascii.json`.
  The launcher's "No matches" line uses the same player. The frames are plain text in `assets/ascii/`,
  so nothing is computed while the bar runs. Everything is made by `tools/ascii/gen.mjs` from
  [ascii.rest](https://github.com/bas3line/ascii) (MIT) looks. The pill, previews and launcher line work
  out of the box; rendering a wallpaper also needs `node`, `ffmpeg` and a one-time `npm install` in
  `tools/ascii` (the tab says which is missing). See `tools/ascii/README.md`.

## Plugins

A plugin adds one pill to the bar, and can give it a view that opens under it: a card in the Pills
look, the drawer in the Frame look. Plugins are not part of Skua. Each one is a folder you put in
`~/.config/skua/plugins/`, and the bar is complete without any. They are for what only your own
setup has, such as the state of a server of yours.

A plugin is QML that runs inside the bar and can do whatever the bar can: install only one you have
read, or whose author you trust.

- **Install one:** put its folder in `~/.config/skua/plugins/` and restart the bar (see
  [If it misbehaves](#if-it-misbehaves); the folder is read once, at start). The folder's name is
  the pill's id: lower-case letters, digits and hyphens, a letter first, and not the name of a pill
  or popup the bar has itself (`clock`, `calendar` ...). The pill shows up in the settings window's
  **Layout** tab with the others, in the right-hand group at first, and can be moved or switched
  off there.
- **Remove one:** delete its folder and restart the bar. `bar.json` keeps the pill's place, in case
  the plugin comes back.
- **Open its view from a key:** `quickshell ipc -c skua call bar plugin <id>`.
- **It does not show up:** `quickshell log -c skua | grep plugin` names every plugin that was not
  loaded, with the file, the line and the reason. The bar goes on without it.

### Writing one

The folder needs one file, `Plugin.qml`. This is all of `~/.config/skua/plugins/hello/Plugin.qml`:

```qml
import QtQuick
import qs.singletons    // BarPlugin, and the bar's Theme, Popups, BarConfig ...
import qs.components    // BarItem, Chip, SwitchRow ...

BarPlugin {
    name: "Hello"                 // the pill's name on the Layout tab

    pill: Component {             // made once for each screen's bar
        BarItem {
            text: "hello"
            fg: Theme.accent
        }
    }

    view: Component {             // optional: opens when the pill is clicked
        Item {
            implicitWidth: 240
            implicitHeight: 80

            Text {
                anchors.centerIn: parent
                text: "Hello from a plugin"
                color: Theme.t1
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }
        }
    }
}
```

| `BarPlugin` property | what it is |
|---|---|
| `name` | the pill's name on the Layout tab |
| `pill` | the pill's content. A `BarItem` gives you `text`, `fg` and the signals `clicked`, `rightClicked`, `middleClicked` and `scrolled`; with a `view`, a click opens and closes it. In the card of the pills that have no room, Tab reaches it and keys click it; give it `reachable: false` if a click does nothing |
| `view` | what opens under the pill: an `Item` with an implicit width and height. If it has the properties `screenInfo` and `active` (plain ones, not `required`), the bar sets them to the screen it is on and to whether it is open |
| `available`, `reason` | `available: false` takes the pill off the bar and keeps the view shut; `reason` says why on the Layout tab ("Not set up") |
| `pluginId` | the folder's name, set by the bar: the pill's id in `bar.json` and for `BarConfig.isHidden(id)` |

Other QML files in the folder are used by their names (`HelloView.qml` is `HelloView {}`). The pill
is made once per screen, so what all of them share, and the view with them, belongs in one place:
either inside the `BarPlugin` itself (it takes timers, files and other objects as children) or in a
singleton of the plugin's own, declared in a `qmldir` file beside it (`singleton HelloState 1.0
HelloState.qml`) and reached with `import "."` in the files that use it.

`qs.singletons` and `qs.components` are the bar's own parts, not a fixed interface: a plugin that
uses more of them than the table above names may need a change when Skua does.

## What's inside

```
shell.qml               starts the bar on every screen
components/             the bar and each of its pills, and the two looks' hosts (PillsHost, FrameHost)
components/views/       what is inside each popup, shared by the Pills cards and the Frame drawers
singletons/             shared pieces: theme, looks, settings, wallpaper, compositor connection (niri, Hyprland)
shaders/                the Frame look's shadows: GLSL sources and the compiled .qsb files the bar loads
scripts/                helpers: putting the wallpaper up, network status, IP hiding, drafting a changelog entry
themes/                 the ten built-in colour themes
matugen/                an optional template, for driving the colours from your own matugen setup
screenshots/            pictures for this page
assets/ascii/           text frames for the ASCII pill and the launcher's empty state
assets/logo/            the logo: app icon, the bird alone, and the heading for light and dark pages
assets/fonts/           Skerrie Round, the typeface of Skua's name in the settings window, and Skerrie Caps
tests/                  unit tests for the script libraries (node --test tests/)
tools/ascii/            generator for those frames and for animated ASCII wallpapers (needs node)
tools/skua-helper/      Skua's Rust helper: night light, clipboard, Bluetooth, network and wallpaper colours
tools/build-shaders.sh  rebuilds the compiled shaders after a change to their sources
.github/workflows/      the checks GitHub runs on every push: tests, linters, secret and dependency scanners
CHANGELOG.md            what changed in each version
```

## Coming from tern-bar

Skua is tern-bar under a new name, with the same features. To move an existing install over, stop the
bar and move its folders (these are the default places; use yours if you set `XDG_CONFIG_HOME` or
`XDG_STATE_HOME`):

```bash
quickshell kill -c tern-bar
mv ~/.config/quickshell/tern-bar ~/.config/quickshell/skua
mv ~/.config/tern-bar ~/.config/skua
mv ~/.local/state/tern-bar ~/.local/state/skua
git -C ~/.config/quickshell/skua remote set-url origin https://github.com/Tsukabe-Admin/skua
```

Then, in your niri or Hyprland config, change every `-c tern-bar` to `-c skua` and the settings
window's title rule to `^skua settings$`. Rename any `TERN_BAR_…` variable you set to `SKUA_…`, and
in a matugen template `[templates.tern-bar]` becomes `[templates.skua]` with the new paths. If your
compositor starts `wl-paste --watch cliphist store` or wlsunset, remove those lines: Skua keeps the
clipboard history itself now (it imports cliphist's once) and runs night light itself. Install
Skua's helper program, and remove the old Bluetooth helper if you had one:

```bash
cargo install --path ~/.config/quickshell/skua/tools/skua-helper --root ~/.local
rm -f ~/.local/bin/tern-bar-bt-agent ~/.local/bin/skua-bt-agent
```

Start the bar with `quickshell -c skua` (or log out and in again).

## If it misbehaves

To restart it by hand on niri:

```bash
quickshell kill -c skua
NIRI_SOCKET=$(ls /run/user/$UID/niri.wayland-1.*.sock) quickshell -c skua --daemonize
```

On Hyprland, run `quickshell kill -c skua` and then `quickshell -c skua --daemonize` from a
terminal inside Hyprland, which already has `HYPRLAND_INSTANCE_SIGNATURE`.

Without `NIRI_SOCKET` (niri) or `HYPRLAND_INSTANCE_SIGNATURE` (Hyprland) the bar still starts, but
workspaces and the window name stay empty.

## Versions

A version is named after the day it was made (`2026.12.20`; a second one that day would be
`2026.12.20.1`). [CHANGELOG.md](CHANGELOG.md) lists what changed in each one, newest first. The
settings window's **About** tab shows the version you have and that list
(`quickshell ipc -c skua call settings about` opens it).

## Status

It runs every day on my machine (Arch, niri, Quickshell 0.3.2, two monitors), in the Frame look.
Hyprland support, in both looks, was checked in a nested Hyprland 0.57 with a Lua config, but is
not used day to day yet. The brightness pop-up was checked against a stand-in backlight folder: the
machine has no backlight. It has not been tested on every distro, GPU or Quickshell version yet.

## Contributing

Bug reports, ideas, pull requests and questions are welcome — especially from people who know QML
or Quickshell better than I do. Screenshots of odd behaviour are just as useful as patches. I am
happy to help with this project or any other; open an issue or say hello. See
[CONTRIBUTING.md](CONTRIBUTING.md) for what is useful in a report or a PR.

## License

MIT. See `LICENSE`. The typefaces in `assets/fonts/`, Skerrie Round and Skerrie Caps, are under the SIL
Open Font License 1.1; their shared licence is beside them.
