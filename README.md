# Zone Snap

![Dragging a window into a zone](docs/zone-snap.gif)

A Windhawk mod that does the part of PowerToys' **FancyZones** most people
actually use: drag a window, a translucent overlay shows the layout's zones,
drop it and the window snaps into the zone under the cursor. It is one C++ file
that Windhawk compiles and runs in a small process of its own — no code inside
Explorer, no hooks, no service, no tray icon.

```
drag · overlay with the zones · drop · window in place
```

## Install

Once it is in the Windhawk catalogue, install it from Windhawk like any other
mod. Until then:

1. Windhawk → **Create a new mod**.
2. Paste the whole of `zone-snap.wh.cpp` (metadata, readme and settings blocks
   included — Windhawk reads them).
3. **Compile**. Adjust the settings that appear and turn the mod on.

Windhawk starts a process for the mod; nothing else to restart.

Requires Windhawk 1.7.3 or later on Windows 11 x64.

### Offline install (no UI)

Windhawk has no CLI for installing mods, but it keeps everything in
`C:\ProgramData\Windhawk` plus `HKLM\SOFTWARE\Windhawk`. `tools\install-windhawk.ps1`
reproduces the four things its UI writes (source, DLL, registry key, default
settings) and restarts Windhawk. It needs elevation, so run it from an elevated
shell or let it prompt:

```powershell
# build with Windhawk's clang and put the DLL in ProgramData
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-dll.ps1
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass',
  '-File',"$PWD\tools\install-windhawk.ps1",'-DllPath',"$PWD\build\local@zone-snap_0.1.0_1.dll"

# and to remove it
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass',
  '-File',"$PWD\tools\uninstall-windhawk.ps1"
```

Compiling inside Windhawk is still the normal path: the UI recompiles the mod
whenever you press **Compile**, and that build replaces the one installed this
way.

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
[2x2] grid:2x2; [TwoColumns] cols:50,50; [Three] cols:33,34,33
```

## Hotkeys

Enabled by the `hotkeys` setting, registered by the mod's own process so they
act on the focused window of any app. The digits are the **numpad** ones, with
NumLock on: a global `Ctrl+Alt+<top-row digit>` would steal AltGr+digit from
every app on the layouts where AltGr arrives as Ctrl+Alt (German, French,
Polish, …).

- `Ctrl+Alt+Numpad 1` … `9` — move the focused window into zone 1…9.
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
| `activation` | `always`, `hold-shift` (zones only while Shift is held) or `skip-shift` (zones unless Shift is held) |
| `hotkeys` | register `Ctrl+Alt+…` |
| `excludedApps` | comma-separated process names never snapped, `Taskmgr.exe, devenv.exe` |

Changes apply while the mod runs: the settings callback reloads them and
re-registers the hotkeys.

The `activation` setting is there because the zones cover the whole work area:
with `hold-shift`, a drag moves the window normally and the zones appear only
while you hold Shift, so you can still park a window anywhere. Shift is checked
on every tick, so pressing or releasing it mid-drag works both ways.

The overlay, the drag detection and the placement are evaluated on the monitor
the cursor is on: the same active layout is applied to every monitor's work
area.

## Similar mods

- **Tiling Helper** tiles every window of a monitor with one Master+Stack
  layout, using hotkeys, and retiles them as they come and go. Zone Snap has no
  continuous management: its point is the drag, the overlay of the zones while
  the window moves and the drop deciding where it lands; the hotkeys are only a
  shortcut.
- **Snap Commander** moves the active window to halves and corners with
  hotkeys, which overlaps with Zone Snap's hotkeys only: it has no layouts and
  no overlay while dragging.
- **Slick Window Arrangement** snaps a window to screen edges and to the edges
  of other windows; it has no layouts and no zone overlay.
- **MultiWM** manages windows continuously and per virtual desktop; Zone Snap
  only acts on the window being dropped.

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
- The window of an app running as administrator is not moved: the mod has the
  rights of the current user, exactly like FancyZones.

Those are deliberate: each one is a feature of its own and none of them is
needed to get "drag here, land here" working reliably.

## Development

```powershell
# Compile the mod with MSVC (no Windhawk UI) to check syntax
powershell -NoProfile -ExecutionPolicy Bypass -File tools\syntax-check.ps1

# Compile and run the layout and zone geometry test
powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

# Build the real DLL (Windhawk's clang + windhawk.lib) to install it
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-dll.ps1
```

Both scripts need Visual Studio Build Tools with C++ and Windhawk installed:
they borrow `windhawk_api.h` from Windhawk's own compiler directory and compile
the real mod source with `WH_EDITING`, which is the mode in which the `Wh_*`
API becomes inline stubs. `tests\zone-math.test.cpp` includes `zone-snap.wh.cpp`
directly, so it exercises the same parser and geometry the mod runs.

### How it works

- The mod is a *tool mod*: `@include windhawk.exe` plus the launcher snippet
  from [Windhawk's wiki](https://github.com/ramensoftware/windhawk/wiki/Mods-as-tools:-Running-mods-in-a-dedicated-process),
  so the code runs in a dedicated process instead of inside Explorer. It hooks
  nothing.
- `SetWinEventHook(EVENT_SYSTEM_MOVESIZESTART/MOVESIZEEND, WINEVENT_OUTOFCONTEXT)`
  sees window moves of every process from a single place.
- A worker thread owns everything: a message-only window (hotkeys, the drag
  timer) and a `WS_EX_LAYERED` overlay window painted with
  `UpdateLayeredWindow` and 32-bit premultiplied alpha. `Wh_ModUninit` posts
  `WM_QUIT` to that thread and waits for it, so the DLL is never unloaded with
  code still running.
- On drop, the placement is posted as a message so the shell finishes its own
  move handling first, then `SetWindowPos` puts the window in the zone; a
  maximised window is restored first.

## License

MIT. The tool mod launcher at the end of `zone-snap.wh.cpp` is Windhawk's
snippet, also MIT.
