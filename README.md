# SzramaRom

SzramaRom is an effort to bring new life to the ROM MUD codebase. It has long
been my favorite MUD codebase, and over the years I have often started it up
locally to run around to the old familiar areas. I'm sure there are others out
there like me, so feel free to speak up and pitch in!

This tree is a **ROM 2.4 beta** derivative that started from **QuickMUD** (itself
a stock ROM 2.4b6 server with color, OLC, mob programs, Erwin's copyover, and
Erwin's noteboard already applied). The game still plays as stock ROM Midgaard
and the usual shipped areas, with bug fixes and a handful of features added in
this fork.

## Goals

- Fix known bugs in the ROM codebase.
- Patch in the major features released over the years.
- Spice up the stock ROM areas with mob programs.
- Target generic races and classes for inclusion.

## What's in the repository

| Path | Purpose |
| --- | --- |
| `src/` | C sources, the active `Makefile`, and the `rom` binary after you build |
| `area/` | Area files (`.are`), `area.lst`, help, `qmconfig.rc`, and the `startup` script |
| `player/` | Saved player files (one file per character name) |
| `gods/` | Trust levels for immortal players |
| `log/` | Boot logs written by `area/startup` (`1000.log`, `1001.log`, …) |
| `notes/` | Flat files for the in-game note boards |
| `doc/` | Original ROM, Merc, Diku, and QuickMUD documentation and licenses, plus `gmcp.txt` |
| `clients/mudlet/` | Ready-to-install Mudlet status-panel package and its README |

Older Makefile variants (`src/Makefile.linux`, `Makefile.normal`,
`Makefile.solaris`) are leftovers from the stock tree. They do not list zlib or
the newer source files. Use `src/Makefile`.

## Building

You need a C compiler, `make`, and **zlib** (for MCCP v2). On Debian or Ubuntu
that is typically `build-essential` and `zlib1g-dev`. On Fedora or similar,
`gcc`, `make`, and `zlib-devel`. On macOS, the Xcode Command Line Tools are
enough: the SDK already ships zlib, and `src/Makefile` links with `-lz` after
the object files so the macOS linker finds it.

```sh
cd src
make
```

That produces `src/rom`. The default flags are `-Wall -O -ggdb -DNOCRYPT
-DQMFIXES` and `-lz`. `-DNOCRYPT` stores passwords in plain text in player
files (the QuickMUD default). To use `crypt()` on Linux instead, switch to the
commented crypt lines in `src/Makefile`, and keep `-lz` on the link line.

The tree includes build and link fixes for Apple clang and modern GCC.
`src/merc.h` defines `unix` when the compiler sets `__APPLE__` or `__unix__`
but not the traditional `unix` macro, so the Unix socket path is used on macOS.

## Running

The process must be started with its current directory in `area/` (area files,
`copyover.data`, and `../src/rom` are resolved from there). The default port is
**4000**. A port, if you give one, must be greater than 1024.

```sh
cd area
../src/rom              # port 4000
../src/rom 4000
../src/rom --builder-checks
../src/rom 4000 --builder-checks
```

`--builder-checks` may appear before or after the port. It is off by default.
When it is on, boot logs `Builder checks enabled.` and then:

- **Fix_exits** warnings for non-reciprocal exits (skipped for exits flagged
  `EX_ONEWAY`, and for rooms in vnum range 1200–1299)
- **Check Levels** reports when a reset loads an object that looks too high
  (or a weapon that looks too low) for the mob it is given to, and when a
  socketable item slotted by an `A` reset is more than 3 levels above the
  mob carrying it or more than 5 levels above the item it is slotted into

These are meant for a non-production environment.

### Startup script

`area/startup` is a `csh` loop (from Furey, with additions from Tony and
Alander). It starts `../src/rom` on port 4000, or on the port you pass, logs to
`../log/1000.log` (then 1001, 1002, …), and restarts the game after a 10-second
pause unless `area/shutdown.txt` is present.

```sh
cd area
./startup
./startup 4000
```

The script does not pass `--builder-checks`; add it on the `../src/rom` line in
the script if you want those diagnostics on every boot.

### Copyover

Immortals can use `copyover` (Erwin's copyover, from QuickMUD) to replace the
running binary without dropping players. The command writes `copyover.data` in
the current (`area/`) directory, saves each playing character, shuts down MCCP
and GMCP on those sockets (they are offered again after recover), and `execl`s
`../src/rom` with the same port and listening file descriptor:

```text
../src/rom <port> copyover <fd>
```

If the process was started with `--builder-checks`, copyover passes that flag
through. Keep the new binary at `src/rom` before you copyover; that is the path
the running server execs.

## Features already in this tree

**From QuickMUD and earlier SzramaRom work:**

- Color, an advanced noteboard, and OLC with mob programs
- `scan` and `donate`
- Vassago's quest code, with Diana the questmaster in **The Renovated
  Reception** (upstairs from the entrance hall of the Grunting Boar Inn in
  Midgaard)
- A fuller `prompt all`, plus `autotick` for tick notifications

**Added in this fork (on `master`):**

- **macOS and modern GCC builds**, including the `unix` define described above
  and warning/link fixes so Apple clang and current GCC can compile the tree
- **`EX_ONEWAY`**, an exit flag for intentional one-way exits. Builders can
  set it in OLC; `fix_exits` skips those exits when `--builder-checks` is on
- **`--builder-checks`**, the boot-time diagnostics described under [Running](#running)
- **MCCP v2** (telnet option 86, `COMPRESS2`; MCCP v1 is not implemented).
  Players can check or toggle it with:

  ```text
  compress
  compress on
  compress off
  ```

- **GMCP** (telnet option 201) for client status panels and Mudlet's generic
  automapper. The server implements `Char.Base`, `Char.Vitals`, `Char.Status`,
  and `Room.Info`. Package formats, handshake, and mapper setup are in
  [`doc/gmcp.txt`](doc/gmcp.txt).
- **A bank at Otho the moneychanger** in Midgaard (mob 3162, room 3334, *A
  Money Changer's Room*, just off Clan Road). You must be in the room with a
  banker. Commands (also on a sign in that room, and in `HELP BANK`):

  ```text
  bank
  bank balance
  bank deposit <amount> gold
  bank withdraw <amount> gold
  bank deposit all gold
  bank withdraw all gold
  ```

  Banked gold is saved with the character and does not count against coin
  weight.
- **A Mudlet status panel** in [`clients/mudlet/`](clients/mudlet/). Install
  `clients/mudlet/SzramaRom-UI.mpackage` from Mudlet's Package Manager (enable
  GMCP on the profile first). It docks a bottom panel with HP, mana, and
  moves gauges, character status, and a combat line, and leaves the main
  console and right-hand mapper free. See
  [`clients/mudlet/README.md`](clients/mudlet/README.md) for install and
  `szui` commands.
- **Object sockets** on armor, weapons, jewelry, clothing, lights, and
  furniture. A socket is an opening on the item; you slot a socketable
  item — a patch, runestone, charm, or resin (`ITEM_SOCKETABLE`) — into
  it with `attach` and remove it with `detach`. Worn items with sockets
  (including lights) grant the socketable item's bonuses to the wearer;
  socketable items in furniture sockets boost regeneration for whoever is
  using the furniture. See `HELP ATTACH` and
  [`doc/sockets.txt`](doc/sockets.txt). Midgaard has two unused demo
  prototypes (not reset into the world): a travel jacket (object 3392)
  with two patch sockets, and a leather patch (object 3393). Builders can
  load those onto a mob with an `E` reset followed by an `A` reset, which
  slots a socketable item into a socket on the most recently loaded object
  (`A 0 <socketable vnum> <limit> <host vnum> <count>`). `S` cannot be used
  for that command, because it already ends the `#RESETS` list.

## Credits and license

This code is a derivative of **ROM 2.4 beta**, copyright 1993–1996 Russ Taylor,
which is itself a derivative of **Merc 2.1** and **DikuMud**. QuickMUD added
OLC, color, copyover, and the noteboard used here.

Please read the original license and credit files before using or operating a
public game. They are kept in `doc/` and have not been removed:

- [`doc/license.doc`](doc/license.doc) — DikuMud license
- [`doc/license.txt`](doc/license.txt) and [`doc/README.merc`](doc/README.merc) — Merc 2.1
- [`doc/rom.license`](doc/rom.license), [`doc/rom.credits`](doc/rom.credits), and
  [`doc/README.rom`](doc/README.rom) — ROM 2.4
- [`doc/README.quickmud`](doc/README.quickmud) and [`doc/QuickMUD.txt`](doc/QuickMUD.txt) — QuickMUD

Those terms require, among other things, due credit for the Diku, Merc, and ROM
authors (including the login sequence and the shipped help text) and they
prohibit operating the game for profit. Follow the files themselves; this
README is only a pointer.
