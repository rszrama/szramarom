# SzramaRom UI for Mudlet

A bottom status panel driven by SzramaRom's GMCP packages. It leaves the main
console and the right-hand mapper free.

The panel shows:

- **HP** (red), **Mana** (blue), and **Moves** (green) gauges (~35% of the
  window, starting at x=70px) with bold, centered `4200/4200` captions.
  Labels sit in a left-aligned column at x=10px, just wide enough for
  "Moves", with an 8px gap before the bars; the names themselves are
  plain weight (not bold)
- Text uses the main console font (`getFont()` / `getFontSize("main")`)
  at the console size (clamped 11–16pt), or a Menlo / Monaco / Consolas /
  DejaVu Sans Mono / monospace stack at 11pt if that API is missing
- Four status lines in separate labels, on a tighter pitch than the
  bars (~28-30px at 11pt, about 1.25x the original tight spacing),
  vertically centered in the panel, starting just after the bars and
  ending about 20px short of the window edge, in this format:

      Guion, elf mage, neutral (-13)
      Level 60 (102507 to next level)
      Holding 237 gold, 3854 silver
      Currently standing

- When you are fighting you should see all of the following, driven by
  `Char.Status` (with `fighting` as `{ "name": "...", "hp": 85 }`):

      1. The position line becomes `Currently fighting`
      2. A fifth status line appears: `Fighting Hassan (85%)` (name and
         remaining hit points as a percent)
      3. An orange opponent gauge appears under the three vital bars, same
         width, with a centered caption such as `85%`, and a plain-weight
         `Enemy` label in the left column beside it
      4. The bottom panel grows only as much as needed (the taller of the
         four bars or the five status lines), then shrinks when
         `fighting` is null

On connect it sends:

```
Core.Supports.Set ["Char 1", "Char.Vitals 1", "Char.Status 1", "Room 1"]
```

`Char 1` enables `Char.Vitals`, `Char.Status`, and `Char.Base` on the server
(parent-prefix match). `Room 1` enables `Room.Info`, so Mudlet's Generic Mapper
keeps receiving room data. Do not remove `Room` from that list.

## Install

1. Open your SzramaRom profile in Mudlet.
2. Confirm **GMCP** is enabled (Settings / Preferences, connection or protocol).
3. Open **Package Manager** (`Alt+O`, or the Packages window) and click **Install**.
4. Choose `clients/mudlet/SzramaRom-UI.mpackage` from this repository (or a copy
   of that file).
5. If you want the automapper, install Mudlet's **Generic Mapper** the same way
   if it is not already present.
6. Connect and log in. The panel should appear along the bottom and fill in
   once the server sends `Char.Base` / `Char.Vitals` / `Char.Status`.

If you install the package while already logged in, it will send
`Core.Supports.Set` immediately and paint any GMCP tables already in memory.

**Upgrading from an earlier build:** uninstall the old package first, install
this one, then restart Mudlet (or type `szui reset`) if the layout looks
stale — leftover Geyser objects from a previous install can keep an empty
left margin or hide the HP/Mana/Moves labels.

Commands:

- `szui hide` — hide the panel and give the space back to the console
- `szui show` — show it again
- `szui reset` — tear down any leftover Geyser objects and rebuild the panel

## Uninstall

1. Open **Package Manager** (`Alt+O`).
2. Select **SzramaRom-UI** and click **Uninstall** (or Remove).
3. The bottom border should clear; if a strip of empty space remains, reconnect
   or type `lua setBorderBottom(0)` once.

## Rebuild

From this directory:

```
./build.sh
```

That runs `build.py`, which packs `config.lua` and `SzramaRom-UI.xml` into
`SzramaRom-UI.mpackage`. The Lua sources in `src/` are the ones to edit; the
`.mpackage` is rebuilt from them and is committed so you can install it
directly.

To syntax-check the sources (Lua 5.1-compatible; Mudlet uses 5.1):

```
luac -p src/*.lua
lua test/harness.lua
```

## What this does not do

The package does not draw the map; use Mudlet's Generic Mapper with
`Room.Info`. It has not been click-tested inside the Mudlet GUI in this
change — please have a look at the gauges, the fighting line, and a resize
after you install it.
