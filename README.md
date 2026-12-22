<p align="center"><img src="assets/banner.png" alt="ViceSuite" width="100%"></p>

# ViceSuite

[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-FF2A85)](LICENSE)
[![Release](https://img.shields.io/github/v/release/PEVsufferer/ViceSuite?color=29C2FF)](https://github.com/PEVsufferer/ViceSuite/releases/latest)
![Platform: Windows x64](https://img.shields.io/badge/Platform-Windows%20x64-FFB02E)
![API: DirectX 12](https://img.shields.io/badge/API-DirectX%2012-FF708F)

ViceSuite is six small, open-source mods for DirectX 12 games on Windows x64. They share:
- one look: the same palette and icons;
- one conflict-free keymap;
- one place for settings and logs.

You can install any one of them on its own or all six together. Each mod ships from its own repository; this hub holds:
- the shared brand assets;
- the docs that span the suite;
- the script that builds the all-in-one download.

## The mods

| | Mod | What it does | Latest (v1.0.1 bundle) |
|---|---|---|---|
| <img src="assets/source/ASI.png" width="48"> | **[ViceASI](https://github.com/PEVsufferer/ViceASI)** | Small, auditable x64 `.asi` loader with a Setup & Plugin Manager. The others load through it. | [v1.2.1](https://github.com/PEVsufferer/ViceASI/releases/latest) |
| <img src="assets/source/menu.png" width="48"> | **[VImenu](https://github.com/PEVsufferer/VImenu)** | Single-player, offline mod menu and trainer overlay. | [v1.2.2](https://github.com/PEVsufferer/VImenu/releases/latest) |
| <img src="assets/source/cam.png" width="48"> | **[ViceCam](https://github.com/PEVsufferer/ViceCam)** | Freecam, teleport and benchmark-tour overlay for controller and keyboard/mouse. | [v1.2.2](https://github.com/PEVsufferer/ViceCam/releases/latest) |
| <img src="assets/source/mon.png" width="48"> | **[ViceMon](https://github.com/PEVsufferer/ViceMon)** | In-process performance HUD and FrameView-compatible CSV benchmarker. | [v1.2.1](https://github.com/PEVsufferer/ViceMon/releases/latest) |
| <img src="assets/source/drive.png" width="48"> | **[ViceDrive](https://github.com/PEVsufferer/ViceDrive)** | In-vehicle digital dash (speed, RPM, gear, G-meter, 0–100 timer) with automatic live telemetry from the game's script natives (or your own pointer chain), and a car radio for streams, local playlists and Spotify (car sync). | [v1.2.2](https://github.com/PEVsufferer/ViceDrive/releases/latest) |
| <img src="assets/source/crash.png" width="48"> | **[ViceCrash](https://github.com/PEVsufferer/ViceCrash)** | Crash catcher, D3D12 DRED GPU-fault analyzer and report viewer. | [v1.2.1](https://github.com/PEVsufferer/ViceCrash/releases/latest) |

## Install

**All-in-one with the Manager (quickest):**
1. Download `ViceSuite-AllInOne.zip` from the [latest ViceSuite release](https://github.com/PEVsufferer/ViceSuite/releases/latest) and extract it anywhere outside the game folder.
2. Double-click `ViceSuite-Manager.bat`. It's a console menu (plain PowerShell, no modules, no admin) that:
   - finds your plugin folder (`plugins\`, `scripts\` or a launcher's `mods\` folder), or takes any path you paste;
   - **[I]** installs or updates all five plugins, keeping a disabled one disabled;
   - **[P]** installs the ViceASI proxy as `winmm.dll`, `dinput8.dll` or `version.dll` in the game folder. It never overwrites another mod's DLL: chain-loading one is left to `ViceASI-Setup.exe`;
   - **[1-6]** enables or disables a mod by renaming `<Mod>.asi` to `<Mod>.asi.disabled`, the same convention Setup uses, and shows each mod's version and whether it matches the bundle;
   - **[C]** sets the most used options: ViceDrive `show_dash`, `spotify_car_sync`, `spotify_cabin_eq`, `demo_mode`; ViceMon `HudCorner` and `HudMode`. It backs up each `.ini` (`.ini.bak-<date>`) before its first change.

   It also runs non-interactively, e.g. `.\ViceSuite-Manager.ps1 -Install -Target <plugin folder>`, `-Toggle ViceCam`, `-Set ViceMon.HudCorner=1` or `-Status`.

**All-in-one by hand:**
1. Extract `ViceSuite-AllInOne.zip` as above.
2. Run `ViceASI\ViceASI-Setup.exe`, choose the game folder and install **one** proxy DLL. `winmm.dll` is the default. Use `dinput8.dll` or `version.dll` only if `winmm.dll` is already taken. The three files in `ViceASI\dlls\` are alternatives: never copy all of them.
3. Copy what you want from `plugins\` into `<game folder>\plugins\`, or add the `.asi` files with Setup's **+ Add .asi...**. Keep `ViceCrashUI.exe` next to `ViceCrash.asi`.
4. Start the game.

**One mod at a time:** every repo's release page has its own `<Mod>-v<version>-win64.zip` and install steps. The plugins work with any x64 ASI loader; ViceASI is just the one built for them.

Check a download against the `SHA256SUMS.txt` attached to the same release:

```powershell
Get-FileHash .\ViceSuite-AllInOne.zip -Algorithm SHA256
```

## Keymap

The default keys never overlap, so all six mods can run at once. Every bind fires only on its exact modifier set, so `Ctrl+F12` is not `F12`. You can rebind any of them in the mod's settings or `.ini`.

| Mod | Keyboard | Controller | Action |
|---|---|---|---|
| VImenu | `F7` (ignored while `Alt` is held) | `RB + X` | Open / close the menu |
| VImenu | `Ctrl+Shift+N` | | Toggle noclip (menu closed) |
| VImenu | `F3` | `Y` | Quick-Search (menu open) |
| ViceCam | `F12` | `L3 + R3` | Toggle FreeCam |
| ViceCam | `F11` | `LB + RB + Y` | Toggle trainer menu |
| ViceCam | `Ctrl+T` | `LB + RB + A` | Teleport player to camera (FreeCam only) |
| ViceCam | `Ctrl+F1` / `Ctrl+F4` | | Toggle / move status pill |
| ViceMon | `Ctrl+Shift+M` | | Cycle HUD mode |
| ViceMon | `Ctrl+Shift+B` | | Start / abort a benchmark capture |
| ViceMon | `Ctrl+Shift+R` | | Reset live stats |
| ViceMon | `Ctrl+Shift+C` | | Cycle HUD corner |
| ViceDrive | `F8` | | Open / close the radio panel |
| ViceDrive | `Shift+F8` | | Show / hide the dash |
| ViceDrive | `[` / `]` or wheel, `,` / `.`, `\`, `'` | | Station, volume, mute, power (radio panel open); on the Spotify station `[` / `]` skip tracks and `Shift+[` / `Shift+]` change station |
| ViceCrash | none | | Opens by itself after a crash; run `ViceCrashUI.exe` for Pre-Flight Scan |
| ViceASI | none | | Configure with `ViceASI-Setup.exe` |

While a menu is open it takes the keys it uses, and the game and the other mods don't see them. When the menu is closed, the game gets its keys back.

## Where files go

At run time the mods keep their settings and logs in their own folders under `%LOCALAPPDATA%\ViceSuite\`, never in the game folder:

```
%LOCALAPPDATA%\ViceSuite\
├── ViceASI\     ViceASI.log
├── VImenu\      VImenu.ini, VImenuWaypoints.ini
├── ViceCam\     ViceCam.ini, ViceCamWaypoints.ini
├── ViceMon\     ViceMon.ini, FrameView benchmark CSV/JSON files
├── ViceDrive\   ViceDrive.ini, stations.json, playlists\ (your music)
└── ViceCrash\   ViceCrash.ini, ViceCrashLogs\ (reports, minidumps)
```

There are a few exceptions:
- `ViceASI.ini` stays beside the proxy DLL, because it is the install config Setup writes.
- An `.ini` you leave beside an `.asi` is read as the default for that mod.
- ViceCrash falls back to `%TEMP%` if `%LOCALAPPDATA%` is not writable.

To start a mod from scratch, delete its folder. To uninstall it completely, run Setup's **Uninstall**, remove the `.asi` files and delete `%LOCALAPPDATA%\ViceSuite\`.

## How the mods share the game

The mods have to share the same DirectX 12 swap chain, command queue and window. They coordinate like this:
- **One D3D12 hook, chained.** A named `Local\ViceSuite_D3D12HookInit` mutex makes sure only one mod at a time installs the hooks, and the others chain onto it. `ExecuteCommandLists` is passed through atomically, so every mod sees each frame's command lists once.
- **One window-procedure chain.** A `Local\ViceSuite_WndProcInit` mutex serialises subclassing. Each mod puts its `WndProc` back when it unloads, and input that an open menu used is not passed on to the game.
- **Device-lost safe.** On `DXGI_ERROR_DEVICE_REMOVED` the overlays release their D3D12 objects and pick up the new command queue instead of crashing.

All six are single-player. Only ViceDrive's radio opens network connections, and only to the stream URLs in its `stations.json`; the other five never do.

## Build the bundle yourself

You need Windows, PowerShell 5.1+ and the [GitHub CLI](https://cli.github.com/). Run:

```powershell
.\scripts\bundle_vicesuite.ps1          # download each mod's latest release and build dist\ViceSuite-AllInOne.zip
.\scripts\bundle_vicesuite.ps1 -Local   # use ..\<Mod>\dist\*.zip from sibling checkouts instead
.\scripts\bundle_vicesuite.ps1 -FromBuild VImenu,ViceCam   # take those plugins from ..\<Mod>\build\Release
```

`-FromBuild` only accepts a checkout with no uncommitted changes and a build newer than its sources. The bundle's `README.txt` then lists the version as e.g. `v1.2.2+main.5173201`.

The script checks the bundle and stops if:
- a proxy DLL is anywhere other than `ViceASI\dlls\`;
- a plugin or the Manager is missing;
- a file name appears twice.

To rebuild the brand assets from `assets/source/`, you need Python 3 with Pillow and NumPy:

```powershell
python tools\make_assets.py .. ViceSuite   # this hub's assets\
python tools\make_assets.py <out-root>     # assets\ for all six mod repos
```

## Security & Verification

- **Offline, single-player design:** All six mods are for single-player use only and contain no telemetry or update checks. Five make zero network connections; only ViceDrive's opt-in car radio connects to the stream URLs in your `stations.json` when enabled. Do not use ViceSuite online or alongside anti-cheat software.
- **License:** ViceSuite and all six mods are licensed **GPL-3.0-or-later** (see [LICENSE](LICENSE)). Third-party attributions are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and in each mod's `docs\<Mod>\THIRD_PARTY_NOTICES.md`.
- **Verify downloads:** Every release includes `SHA256SUMS.txt` and GitHub build-provenance attestations:

```powershell
Get-FileHash .\ViceSuite-AllInOne.zip -Algorithm SHA256
gh attestation verify .\ViceSuite-AllInOne.zip --owner PEVsufferer
```

## License

ViceSuite and all six mods are licensed **GPL-3.0-or-later** (see [LICENSE](LICENSE)). Third-party components are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and in each mod's own notices.

They are independent fan projects, not affiliated with or endorsed by any game publisher. They are for single-player use only.

Free & open source forever — if you'd like to help cover dev costs or buy me a coffee, [Ko-fi](https://ko-fi.com/devsott) is open (totally optional!).
