# Changelog

What changed in each version of Skua, newest first. A version is named after the day it was made:
`2026.12.20`, and a second one that day would be `2026.12.20.1`. The settings window's **About**
tab shows this file. `scripts/changelog-draft.sh` drafts the next entry from the commit titles
(CONTRIBUTING.md says how a version is made).

## 2026.12.20.1

- Open **Wallpaper → Edit colours** to try a swatch, type a hex colour or pick a pixel from
  the original image. Compare the draft with your current theme before applying it.
- Use **Mix** to choose three accents separately. Main colours the focused workspace, Live
  marks activity, and Apps colours the clock, the Tern label and secondary accents in apps.
- Skua remembers your picks for each picture, even when wallpapers rotate. Apply **Auto** to
  clear that picture's picks and let Matugen choose again.
- Rebuild `skua-helper` for version 0.3.0 to enable the pixel picker and extra swatches.

## 2026.12.20

The first version with a number. What Skua already does:

- A top bar for niri and Hyprland, in two looks: Pills and Frame.
- An app launcher in the bar: apps, open windows, a calculator, clipboard history and power actions.
- Quick settings: Wi-Fi, Bluetooth, Do Not Disturb, night light, keep awake, sound, brightness and
  the power profile.
- Notifications: pop-ups, and every notification kept under the bell. No other notification
  program needed.
- Calendar, weather, music player, package updates, keyboard layout, battery, CPU and memory pills,
  and a system tray.
- A settings window for the layout (drag pills between groups), the look, the wallpaper and its
  colours, and the ASCII animations.
- Plugins: extra pills from `~/.config/skua/plugins`.
- Pills that do not fit are cut or left out, never drawn over each other; the left-out ones wait
  in a card under the **+N** pill.
- Tab, the arrow keys, Enter, Space and Esc work in the settings window, the cards and the
  right-click menus.
- The settings window has an **About** tab with the version and this list.
