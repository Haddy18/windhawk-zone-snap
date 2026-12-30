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

To use this version with independent monitor layouts, disable any other
copy of Zone Snap first so that only one copy handles the drag and hotkeys.

1. Windhawk → **Create a new mod**.
2. Paste the whole of `zone-snap.wh.cpp` (metadata, readme and settings blocks
   included — Windhawk reads them).
3. **Compile**. Adjust the settings that appear and turn the mod on.

Windhawk starts a process for the mod; nothing else to restart.

Requires Windhawk 2.0 or later on Windows 11 x64.

### Local install (no UI)

Run the Windhawk CLI from the repository directory in an elevated PowerShell window.

```powershell
& "$env:ProgramFiles\Windhawk\windhawk-cli.exe" mod install --strict --file .\zone-snap.wh.cpp
```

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

## Multiple monitors

Move the pointer to a screen and press `Ctrl+Alt+Left` or `Ctrl+Alt+Right`
to cycle that screen's layout. Each monitor starts with the default list
and remembers its own selection. A window dragged between screens uses the
zones on the screen under the pointer when you release it.

For different choices on different screens, open **Settings → Monitor
layouts**. Add one entry for each screen that needs a different list.
For example:

| Monitor | Layouts for this monitor | Result |
| --- | --- | --- |
| Left | `cols:2` | Always two columns |
| Center | `[Code] cols:70,30; [Review] cols:2` | Cycle between two splits |
| Right | `rows:2` | Always two rows |

Enable the mod and choose a connected display by its model,
the last four characters of its serial number and its resolution. The picker
marks the primary display. Moving a screen in Windows keeps its layout.

Zone Snap uses the manufacturer and full text serial from the monitor's
EDID to recognize a screen across port changes and Windows renumbering.
If the serial is missing or has been seen on two screens at once, Zone Snap
uses the Windows device interface path, which can change with the port.
If Windows supplies neither, layout changes last only until the display
configuration or settings change. Windows display numbers are never saved
or matched. Identical labels get a short tag to tell them apart.

**Disconnected screens.** Monitors with a saved rule stay in the picker
with a **Disconnected** label. You can still edit their layouts. When the
screen reconnects, the same entry shows its current resolution and primary
status. Removing a rule removes its disconnected entry. Screens without
rules keep their saved layout selection but only appear while connected.

Existing 0.2.0 rules still match their original device paths. Reselect a
monitor in the picker to save a rule by serial. When a monitor's layout
is first used, Zone Snap checks for a saved selection on its current path.

A list with no valid layouts falls back to **Layouts**. Reordering a list preserves a saved
selection if its full entry still matches.

**Share one layout across monitors** restores the original behavior. It
ignores monitor-specific lists and keeps their selections for the next
time you turn sharing off.

## Hotkeys

Enabled by the `hotkeys` setting, registered by the mod's own process so they
act on the focused window of any app. The digits are the **numpad** ones, with
NumLock on: a global `Ctrl+Alt+<top-row digit>` would steal AltGr+digit from
every app on the layouts where AltGr arrives as Ctrl+Alt (German, French,
Polish, …).

- `Ctrl+Alt+Numpad 1` … `9` — move the focused window into zone 1…9 on its own monitor.
- `Ctrl+Alt+Left` / `Ctrl+Alt+Right` — previous / next layout on the monitor
  under the pointer. Selections survive restarts.

## Settings

| Setting | Meaning |
| --- | --- |
| `layouts` | the layout list above |
| `sharedLayout` | use a single layout across screens (off by default) |
| `monitorLayouts` | optional monitor and layout list pairs |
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
# Compile the mod with Windhawk's clang to check syntax
powershell -NoProfile -ExecutionPolicy Bypass -File tools\syntax-check.ps1

# Test layout parsing, zone geometry, monitor identity and saved selections
powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

# Show the detected models and whether each screen uses a serial or device path
.\build\zone-math-test.exe --monitors

# Build the real DLL (Windhawk's clang + windhawk.lib) to install it
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-dll.ps1
```

The scripts use Windhawk's own compiler and headers. The tests include
`zone-snap.wh.cpp` directly and simulate settings and local storage in
memory. They leave the installed mod and its settings alone.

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
