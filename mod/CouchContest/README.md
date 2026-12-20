# Couch Contest

Local couch battles for [ReSkate](https://github.com/Dingo-Shenanigans/ReSkate) (skate.). Two to eight
players share one controller and one skater and take turns. The overlay blends into skate.'s own score HUD
at the bottom left.

## Modes

- **Line Battle.** Each attempt is one line from the spot. The attempt ends when the game books the line,
  or on a bail. A timer (60 s by default) only makes sure it ends.
- **Spot Battle.** The picker sets a start point and then *sets the spot*: the next trick they land on
  something (a grind, a gap, stairs, a ledge) is the spot. Small ollies or flips on flat ground and small
  stairs on the way there are just the approach and are ignored. The moment the trick is landed clean,
  Couch Contest finds the obstacle under it and marks it with a thin dashed line. Everyone else must land
  a trick on the same spot; a bail does not count, and tricks elsewhere do not count. If the picker bails
  while setting, they try again without a score. The landed set counts as their first attempt. The timer
  is 20 s by default.

Both modes score the line as the game shows it, points × multiplier. In Line Battle a line you bail
counts up to the bail.

## How a battle works

1. Double-tap **Select** (View/Back) to open the menu, pick the mode and players, then **Start battle**.
2. A random player picks the first spot: skate there and **hold D-pad up** to set your session marker. In
   Spot Battle, that is the start point. From there, land your next combo to set the spot.
3. The picker skates first, then everyone in turn. Before each attempt, a card shows who is up. When that
   player presses **A**, the game jumps back to the marker, and then it says GO.
4. Your best attempt is your score for the round. The round winner picks the next spot.
5. Most total points after the last round wins. After the results, Couch Contest leaves the HUD until you
   start a new battle from the menu.

During an attempt, D-pad up is reserved, so nobody can move the spot.

## Install

1. Download `CouchContest-<version>.zip` from the
   [latest release](https://github.com/lazer-coder-blip/CouchContest/releases/latest) and unzip it into
   `<ReSkate>/Mods/`, so you get `<ReSkate>/Mods/CouchContest/reskate-plugin.json`. Keep the folder name
   without a dash.
2. Start the game. ReSkate asks once whether the plugin may have its permissions: overlay, trick and skater
   events, marker events, input, storage, sound, and world raycasts to find the spot's obstacle. Allow them.

## Controls

- **Select (double tap):** open the menu. A single tap still opens the map, and holding it still opens the
  replay editor.
- **In the menu:**
  - D-pad up and down to move, left and right to change values.
  - A to select, B or Select to close.
  - Player names use an on-screen keyboard.
- **A on the card:** start your attempt.
- **Ctrl+F5:** open the menu from the keyboard.
- **Console:** type `contest help` for `start`, `mode line|spot`, `players`, `rounds`, `attempts`, `time`,
  `names`, `skip`, `reset`, `on`/`off` and `status`.

## Settings

- **Battle**
  - **Mode:** Line Battle or Spot Battle.
  - **Rounds:** 3 by default, or endless.
  - **Attempts:** attempts per player and round, 2 by default.
  - **Time:** time per attempt for the current mode, 5 s to 5 min in 5 s steps.
- **Players:** up to 4. A renames a player, X removes one, "+ Add player" adds one.
- **Options:** Multiplier, Sound, Scoreboard, on or off.
- **Last battle:** shows the last result again.
- **How to play:** the rules of both modes in short.
- **Turn off:** gives the controller back completely. Double-tap Select to turn it on again.

## Development

- The plugin is Luau and lives in modules under `mod/CouchContest/plugin/`. The code also has to run under
  Lua 5.4, because the simulation needs it.
- `lua test/sim.lua` runs a simulation against a mocked `reskate` API.
- `./install.sh` checks every module and copies the package to `$RESKATE_DIR/Mods/CouchContest`.
- `tools/package.sh` runs the checks and builds `dist/CouchContest-<version>.zip` for a release.
- The developer notes are in German: `docs/entwicklung.md`. The roadmap is in `PLAN.md`.

## License

MIT, see `LICENSE`.
