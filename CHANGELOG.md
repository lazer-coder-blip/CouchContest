# Changelog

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
