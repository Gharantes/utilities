# Perfect Parry Extender (Lies of P)

A small [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod for **Lies of P** that widens the
**perfect guard (perfect parry) window**. A companion control panel lets you pick the multiplier
from a dropdown and shows live status from the game.

The game's default perfect-guard window is **0.155 s** (about 9 frames at 60 FPS).
At 2x it becomes 0.310 s.

![Control panel](docs/panel.png)

![Multiplier dropdown](docs/panel-dropdown.png)

> Single-player only. This changes a local tuning value on your own machine and does nothing online.

## How it works

Lies of P stores its player combat tuning in an `LActionSystemData` object. Each map spawns a
Blueprint instance of it, `ActionSystemDataBP_C`. One of its float properties is `PerfectGuardDuration`:

| Object                                | Vanilla value |
|---------------------------------------|---------------|
| `ActionSystemDataBP_C` (live, per map) | `0.155`       |
| `Default__LActionSystemData` (class default) | `0.100` |

The mod remembers each object's original value and sets it to `original × multiplier`. It reapplies
the value every 2 seconds and after every map load, so the change survives travel and loading screens.
Switching the mod off puts the original values back.

The panel and the mod communicate through two plain text files in the mod folder:

- `control.txt`: written by the panel, read by the mod (`enabled=1`, `multiplier=2`)
- `status.txt`: written by the mod twice a second (whether it found the setting, the vanilla and active values, a heartbeat)

## Requirements

- Lies of P on PC (Steam)
- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS/releases) **v4.0.0** or newer, plus the Lies of P
  config from `zCustomGameConfigs.zip` on the same release page
- Windows PowerShell 5.1 for the panel (already part of Windows 10/11)

## Installation

1. **Install UE4SS.** Extract `UE4SS_vX.zip` into
   `Lies of P\LiesofP\Binaries\Win64\`, so that `dwmapi.dll` and the `ue4ss\` folder sit next to
   `LOP-Win64-Shipping.exe`.
2. **Apply the Lies of P config.** From `zCustomGameConfigs.zip`, copy the contents of the
   `Lies of P` folder (`UE4SS-settings.ini` and `UE4SS_Signatures\`) into `Win64\ue4ss\`, replacing
   the existing files.
3. **Install the mod.** Copy `mod\PerfectParryExtender` from this folder into `Win64\ue4ss\Mods\`.
4. **Enable it.** In `Win64\ue4ss\Mods\mods.txt`, add this line *above* the `Keybinds : 1` line:
   ```
   PerfectParryExtender : 1
   ```

The final layout:

```
Lies of P\LiesofP\Binaries\Win64\
├─ LOP-Win64-Shipping.exe
├─ dwmapi.dll
└─ ue4ss\
   ├─ UE4SS.dll
   ├─ UE4SS-settings.ini          (Lies of P version)
   └─ Mods\
      ├─ mods.txt                 (+ PerfectParryExtender : 1)
      └─ PerfectParryExtender\
         ├─ Parry Panel.bat
         ├─ panel.ps1
         └─ Scripts\main.lua
```

## Usage

1. Start the game normally.
2. Double-click **`Parry Panel.bat`** in the mod folder. You can open it before or after the game starts.
3. Load your save. The panel shows **"Found parry setting - applied"** once the mod has found the value.
4. Pick a multiplier. It takes effect within about half a second, with no restart.

Borderless or windowed mode works best, because the panel stays on top of the game.
In exclusive fullscreen you'd need Alt-Tab, or use the hotkeys instead.

| Hotkey | Action |
|--------|--------|
| F7 | Toggle the extension on/off |
| F8 | Next multiplier (also turns the extension on) |
| F6 | Full rescan, if the panel stays on "Searching..." |

The panel picks up hotkey changes automatically.

**Checking that it works:** select **10x** (about a 1.5 s window) and hold guard a little early
against an easy enemy. Parries should become almost automatic. Then pick a reasonable value.
1.5x to 2x is a noticeable but fair boost.

## Troubleshooting

- **The panel says "Not running" while the game is open:** UE4SS isn't loading. Check that
  `dwmapi.dll` is next to `LOP-Win64-Shipping.exe` and read `Win64\ue4ss\UE4SS.log`.
- **The panel stays on "Searching...":** load into the world (not the title screen), then press F6.
- **Every line the mod writes** appears in `Win64\ue4ss\UE4SS.log` with the prefix `[PerfectParryExtender]`.
- **Uninstall:** delete `dwmapi.dll` and the `ue4ss` folder from `Win64`. The game files themselves are never modified.

## Compatibility

Tested with UE4SS v4.0.0 on the Steam version of Lies of P (December 2026 build, including the
Overture DLC areas). A game update could rename `PerfectGuardDuration` or its owner class. If that
happens, F6 searches every loaded class for the property name and logs what it finds.

## Credits & license

- Built on [UE4SS (RE-UE4SS)](https://github.com/UE4SS-RE/RE-UE4SS), which isn't included in this repo. Download it from its releases page.
- Lies of P is a trademark of its respective owners. This is an unofficial fan mod, not affiliated with or endorsed by its developers or publisher.
- This mod's code is released under the [MIT License](LICENSE).
