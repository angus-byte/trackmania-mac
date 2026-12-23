# Trackmania (2020) on Apple Silicon Macs

![Trackmania running on an Apple Silicon Mac](images/banner.jpg)

A small installer and launcher that gets Trackmania (2020) running on an M-series Mac using only free, open-source parts. No CrossOver, no Windows licence, no virtual machine.

It sets up a private Wine environment, installs Ubisoft Connect into it, and puts a **Trackmania** app in your Applications folder.

## Status

Tested on one machine: Mac Studio M2 Max, 32 GB, macOS 15.6.1, December 2026.

| | |
|---|---|
| Ubisoft Connect login | works |
| Downloading and installing the game | works |
| Game starts, menus, driving | works, runs smoothly at 1080p |
| Online sign-in from the game | works |
| Multiplayer | not tested |
| Other Macs / macOS versions | not tested |

Known rough edges:

- **Ubisoft Connect is sluggish.** Its windows redraw late and it uses a lot of processor while open. After a click, move the mouse a little and the window catches up. The game itself is not affected.
- The first time you open the app, the game is not installed yet: sign in, go to Library, install Trackmania, then open the app again.

## Install

You need an Apple Silicon Mac, about 12 GB free, and a Ubisoft account.

Open Terminal and paste these two lines, one at a time:

```bash
curl -L https://github.com/angus-byte/trackmania-mac/archive/refs/heads/main.tar.gz | tar -xz -C ~/Downloads
```

```bash
zsh ~/Downloads/trackmania-mac-main/install.sh
```

The installer takes a few minutes. It downloads about 530 MB:

- [Sikarugir](https://github.com/Sikarugir-App) Wine 10 engine and its support libraries (checksums verified)
- [DXMT](https://github.com/3Shain/dxmt), which ships inside the Sikarugir template
- the Ubisoft Connect installer, straight from Ubisoft

Then open **Trackmania** in Applications, sign in to Ubisoft Connect, and install the game from your Library (about 7 GB). After that, opening the app starts the game.

No game files are included in this repository; the banner is a screenshot of the game running on a Mac. The game is downloaded by Ubisoft Connect under your own account.

## Uninstall

Delete `/Applications/Trackmania.app` and `~/Games/TrackmaniaMac`. Your tracks and replays live in `~/Documents/Trackmania` and are left alone.

## Why this works when plain Wine does not

What had to be solved to get this far. Some of it may help with other Ubisoft Connect games, but only Trackmania has been tried.

1. **Wine build.** WineHQ staging 11 crashes Ubisoft Connect's web view. The Sikarugir 11.0 engines exit silently on macOS 15. `WS12WineSikarugir10.0_8` works.
2. **Libraries.** The Sikarugir engine needs the Frameworks folder from the Sikarugir template on `DYLD_FALLBACK_LIBRARY_PATH`. macOS strips `DYLD_*` variables from anything started through `nohup`, `env` or `open`, so the variable has to be set in the last script before `wine`. See `bin/tmwine`.
3. **Blank launcher.** Ubisoft Connect is a Chromium (CEF) app. Its GPU process cannot draw into another process's window under Wine, so the window is blank or white. Start `upc.exe` directly with `--in-process-gpu --no-sandbox`. Do not start `UbisoftConnect.exe`, which launches `upc.exe` without them.
4. **Half-drawn pop-ups.** The install and play pop-ups only drew roughly their top-left 512x256 pixels, and the blank part ignored clicks, so the game could not be installed. Chromium draws in 256-pixel tiles and tiles crossing the pop-up's edge appeared never to be drawn. `--default-tile-width=20 --default-tile-height=20` fixes it.
5. **Game crashes at startup.** With DXMT copied only into the prefix's `system32`, the game still loaded Wine's own OpenGL-based Direct3D and crashed. DXMT's `d3d11.dll`, `dxgi.dll`, `d3d10core.dll`, `winemetal.dll` and `winemetal.so` have to replace the ones inside the Wine build's `lib/wine` folders.
6. `WINEMSYNC=1` is on. The Ubisoft overlay is switched off before every start.

## Layout

```
install.sh        sets everything up; safe to run again
bin/tmwine        runs any command inside the Wine environment
bin/trackmania    what the app runs: starts Ubisoft Connect, then the game
```

Everything is installed under `~/Games/TrackmaniaMac`. Logs are in `~/Games/TrackmaniaMac/logs`.

## Credits

All the hard work is in [Wine](https://www.winehq.org), [Sikarugir](https://github.com/Sikarugir-App) and [DXMT](https://github.com/3Shain/dxmt). This repository is only the glue.

Not affiliated with Ubisoft or Nadeo. Trackmania and Ubisoft Connect are trademarks of Ubisoft Entertainment.
