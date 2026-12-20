# Changelog

## 0.5.0

- Spot Battle tells the spot from the approach: a trick counts as the spot if it has a grind, a drop or
  step up of 0.6 m, goes over something or is in the air for 1 s. Small ollies and flips on flat ground
  and small stairs are ignored. The spot path starts at that trick, not at the approach.
- Spot Battle only scores a landed trick; bails and line ends never score.
- Spot size is automatic (no menu entry, no `radius` command).
- Menu in groups (Battle, Players, Options), values aligned with their labels.
- Players: up to 4, rename with A, remove with X, "+ Add player".
- Time: 5 s to 5 min in 5 s steps. Frame rate moved to the console (`contest fps`).

## 0.4.0

- New menu in the style of skate.'s pause menu: dark fade on the left, big uppercase entries, the brush
  underline on the selection, scrolling.
- "How to play" page in the menu.
- New sounds: spot set and round won.
- Trick names for the set spot also come from the score HUD's header.

## 0.3.2

- Spot Battle: the spot is set the moment the picker lands their trick clean (no bail within 0.7 s),
  without waiting for the line to end. This fixes sets that were never detected.
- The obstacle under the trick is found with world raycasts and marked with a thin dashed line.
- Fixed scoring: ReSkate's line value already includes the multiplier; it was multiplied twice.
- Line end is also detected through the line timer; an old line value no longer blocks an attempt.
- New permission: `world.raycast`.

## 0.3.1

- Spot Battle reworked: the marker is only the start point. The picker sets the spot by landing their next
  combo; its path becomes the spot and is drawn in the world. Others must hit that path (3 m by default).
  A bailed set is retried without a score; the landed set counts as the picker's first attempt.
- Removed the ground ring (it floated at hip height).

## 0.3.0

- Line Battle and Spot Battle with spot picking: the round winner picks the next spot, setting the session
  marker starts the round, most total points wins.
- Spot Battle: one combo per attempt that has to start at the spot, ring on the ground, own timer.
- The HUD is empty outside a battle; results close after 12 s or with A, "Last battle" shows them again.
- D-pad up is reserved during attempts so the spot cannot move.
- Removed the teleport option and the `skater.teleport` permission.

## 0.2.0

- Renamed from Regale to Couch Contest, split into modules, MIT licence.
