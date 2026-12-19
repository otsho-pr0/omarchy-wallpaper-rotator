# Wallpaper Rotator
![](./preview.jpg)
---
A native [Omarchy](https://omarchy.org) Quickshell bar plugin that automatically rotates your desktop wallpaper on a configurable timer using `omarchy-theme-bg-next`, styled dynamically with your active Omarchy theme.
## Features

- **Automatic Rotation:** Cycles through your current theme's wallpapers at a customizable interval (default: `30` minutes).
- **Native Theme Integration:** Automatically adapts colors, fonts, borders, and spacing to your active Omarchy theme and bar configuration.
- **Quick Tray Controls:**
  - **Left-click** the tray icon to open the control popup.
  - **Right-click** the tray icon to pause or resume rotation immediately.
  - **Scroll** over the tray icon to increase or decrease the interval in 5-minute steps.
- **Popup Controls:** Fine-tune the interval (`-` / `+` by 1 minute), choose quick presets (`5m`, `15m`, `30m`, `60m`), skip to the next wallpaper (`Next Now`), or pause/resume.
- **Persistent State:** Saves your interval and pause state across sessions in `~/.local/state/quickshell/wallpaper-rotator.json`.

## Requirements

- **Omarchy** (4.5+ with Quickshell bar plugin support)
- **`omarchy-theme-bg-next`** available in your `$PATH`
- **Nerd Font** (e.g., `Symbols Nerd Font Mono`) for the bar status icons

## Installation

1. Install using git:
   ```sh
   omarchy plugin add https://github.com/otsho-pr0/omarchy-wallpaper-rotator --enable
   ```

## • Removing the Plugin

   ```sh
   omarchy plugin remove otsho-pr0.wallpaper-rotator
   ```

## Usage

| Action | Trigger |
| :--- | :--- |
| **Open / close control popup** | `Left-click` on bar icon |
| **Pause / resume rotation** | `Right-click` on bar icon (or click **Pause / Resume** in popup) |
| **Adjust interval (±5 min)** | `Scroll Up / Down` on bar icon |
| **Adjust interval (±1 min)** | Click `-` or `+` in popup |
| **Set preset interval** | Click `5m`, `15m`, `30m`, or `60m` in popup |
| **Advance wallpaper immediately** | Click **Next Now** in popup |

## Configuration & State

The plugin stores its runtime state automatically in:
```text
~/.local/state/quickshell/wallpaper-rotator.json
```
