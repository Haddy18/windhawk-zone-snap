# Zone Snap

A Windhawk mod that does the part of PowerToys' **FancyZones** most people
actually use: drag a window, a translucent overlay shows the layout's zones,
drop it and the window snaps into the zone under the cursor. It is one DLL
injected into `explorer.exe` — no extra process, no service, no tray icon,
nothing to keep running in the background.

```
Arrastra · overlay con las zonas · suelta · ventana encajada
```

## Install

This is not on the Windhawk catalogue. Build it into Windhawk by hand:

1. Windhawk → **Create a new mod**.
2. Paste the whole of `zone-snap.wh.cpp` (metadata, readme and settings blocks
   included — Windhawk reads them).
3. **Compile**. Adjust the settings that appear and turn the mod on.
4. Explorer restarts once; after that the change is live.

Requires Windhawk 1.6 or later on Windows 11 x64.

### Offline install (no UI)

Windhawk has no CLI for installing mods, but it keeps everything in
`C:\ProgramData\Windhawk` plus `HKLM\SOFTWARE\Windhawk`. `tools\install-windhawk.ps1`
reproduces the four things its UI writes (source, DLL, registry key, default
settings) and restarts Windhawk and Explorer. It needs elevation, so run it
from an elevated shell or let it prompt:

```powershell
# compila con el clang de Windhawk y mete el DLL en ProgramData
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-dll.ps1
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass',
  '-File',"$PWD\tools\install-windhawk.ps1",'-DllPath',"$PWD\build\local@zone-snap_0.1.0_1.dll"

# y para quitarlo
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass',
  '-File',"$PWD\tools\uninstall-windhawk.ps1"
```

Compiling inside Windhawk is still the normal path: the UI recompiles the mod
whenever you press **Compile**, and that build replaces the one installed
this way.

## Layouts

The `Layouts` setting is one line: layouts separated by `;`, the first one is
the default. Each entry is an optional `[name]` plus a spec:

| Spec | Zones |
| --- | --- |
| `grid:3x2` | 3 columns × 2 rows, all equal |
| `cols:50,50` | two equal columns, full height |
| `cols:70,30` | custom widths (weights, normalized to 100) |
| `cols:1,2` | anything proportional: two thirds to the right |
| `cols:3` | a single number means "this many equal parts" |
| `rows:70,30` | custom heights, one column |

Zones are numbered **left to right, top to bottom**; that is the index the
hotkeys use. Default:

```
[2x2] grid:2x2; [DosColumnas] cols:50,50; [Tres] cols:33,34,33
```

## Hotkeys

Enabled by the `hotkeys` setting, registered on Explorer so they act on the
focused window of any app:

- `Ctrl+Alt+1` … `Ctrl+Alt+9` — move the focused window into zone 1…9.
- `Ctrl+Alt+Left` / `Ctrl+Alt+Right` — previous / next layout. The choice is
  stored per user and survives restarts.

## Settings

| Setting | Meaning |
| --- | --- |
| `layouts` | the layout list above |
| `gap` | pixels between neighbouring zones |
| `outerGap` | pixels between the zones and the monitor work area |
| `opacity` | overlay transparency, 0–100 |
| `color` / `highlightColor` | `#RRGGBB` fill and fill-under-cursor |
| `dragToZone` | snap on drop (turn off to keep only the hotkeys) |
| `hotkeys` | register `Ctrl+Alt+…` |
| `excludedApps` | process names never snapped, `Taskmgr.exe, devenv.exe` |

The overlay, the drag detection and the placement are evaluated on the monitor
the cursor is on: the same active layout is applied to every monitor's work
area.

## What it does not do (compared to FancyZones)

- No visual layout editor: layouts are text, including custom *canvas* layouts.
- No spanning one window across two or more zones.
- One active layout for all monitors (FancyZones remembers a layout per
  monitor).
- No "restore the original size" when dragging a window out of its zone.
- Resizing a window is ignored (only moving is zoned); a window that Windows
  itself maximises mid-drag (top edge) cancels the overlay instead of snapping.
- Windows Snap is left untouched, so the top-edge maximise and the snap
  layouts flyout still behave the standard way.

Those are deliberate: each one is a feature of its own and none of them is
needed to get "drag here, land here" working reliably inside explorer.

## Development

```powershell
# Compila el mod con MSVC (sin abrir Windhawk) para comprobar sintaxis
powershell -NoProfile -ExecutionPolicy Bypass -File tools\syntax-check.ps1

# Compila y ejecuta la prueba de layouts y geometria de zonas
powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

# Compila el DLL real (clang de Windhawk + windhawk.lib) para instalarlo
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-dll.ps1
```

Both scripts need Visual Studio Build Tools with C++ and Windhawk installed:
they borrow `windhawk_api.h` from Windhawk's own compiler directory and compile
the real mod source with `WH_EDITING`, which is the mode in which the `Wh_*`
API becomes inline stubs. `tests\zone-math.test.cpp` includes `zone-snap.wh.cpp`
directly, so it exercises the same parser and geometry the mod runs.

### How it works

- `SetWinEventHook(EVENT_SYSTEM_MOVESIZESTART/MOVESIZEEND, WINEVENT_OUTOFCONTEXT)`
  sees window moves of every process from a single place.
- A worker thread owns everything: a message-only window (hotkeys, the drag
  timer) and a `WS_EX_LAYERED` overlay window painted with
  `UpdateLayeredWindow` and 32-bit premultiplied alpha.
- On drop, the placement is posted as a message so the shell finishes its own
  move handling first, then `SetWindowPos` puts the window in the zone; a
  maximised window is restored first.
