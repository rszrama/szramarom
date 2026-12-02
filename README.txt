SzramaRom is an effort to bring new life to the Rom MUD codebase. It has long been
my favorite MUD codebase, and over the years I have often started it up locally to
run around to the old familiar areas. I'm sure there are others out there like me,
so feel free to speak up and pitch in!

Goals:

* Fix known bugs in the Rom codebase.
* Patch in the major features released over the years.
* Spice up the stock Rom areas with Mob Programs.
* Target generic races and classes for inclusion.

Currently patched in:

* This MUD started from the QuickMud codebase, which includes color, an advanced
  noteboard, and OLC with Mob Programs.
* Scan has been fixed, Donate added in, and minimal Autodamage support.
* Vassago's quest code with a questmaster added in the upstairs room of the
  Grunting Boar Inn in Midgaard.
* A beefier `prompt all` and an autotick feature to display tick notifications.
* A `bank` command that allows players to deposit gold with Otho in Midgaard.
* MCCP v2 compression and GMCP output with a Mudlet extension for a status panel.

Running:

    cd src && make
    cd ../area && ../src/rom 4000

The optional --builder-checks flag enables boot-time builder diagnostics
(non-reciprocal exit warnings from fix_exits, and reset "Check Levels"
reports). These are off by default; use them in a non-production
environment. The flag may appear before or after the port number.

The server speaks MCCP v2 (see -- or just connect with Mudlet) and GMCP
for client panels and the automapper.  Packages, message format, and
Mudlet mapper setup are in doc/gmcp.txt.  A ready-to-install Mudlet
status panel is in clients/mudlet/ (see the README there).
