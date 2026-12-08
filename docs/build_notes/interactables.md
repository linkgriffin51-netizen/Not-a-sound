# Build notes: interactables (tech.md 10.4, owner I)

## Files
- Scripts: `scripts/interactables/` door, cellar_door, front_door, storage, pickup, note, light_switch,
  ceiling_bulb, hiding_spot, breakable, inspect_prop.
- Scenes: the 19 scenes in `scenes/interactables/`.
- Test: `scenes/test/test_interactables.tscn` + `scripts/test/test_interactables.gd` (433 checks, about 60 s).
- Render: `tools/render/render_interactables.gd` (25 shots; needs a display, see the header of the file).

## Verification pass: fixes
- Doors that start `open` (door, cellar_door, front_door): the Leaf AnimatableBody3D had
  `sync_to_physics = true`, which put the leaf back to closed after `_ready` set the open pose. It
  now has `sync_to_physics = false`. This affects door_bathroom and door_master_bedroom in the level.
- cellar_door `Broken/PieceA` and `PieceB` were mirrored. At the level placement (5.1, 0.55),
  yaw -90, they now lie at world yaw 25 and -40, at the centres (4.45, 0.55) and (4.05, 0.55) given in level_art A2.
- note_03: the crayon drawing was rotated 180 degrees on the wall. Visual is now (90, 180, 0). The drawing
  quad and collider take the new export `drawing_size` (0.30 x 0.22).
- Storage contents are now shown while the drawer or cabinet is open and hidden again once it is
  closed (`_show_contents`).

## Verified against the spec (no change needed)
- Hook defaults against sound.md Appendix A; loudness against brief 6.3; door, drawer, cabinet,
  unlock, board, deadbolt and drag durations; cellar cues s1_stir, s2_blow_1, s2_blow_2 and s2_burst
  (the padlock skitter 0.25 s later); the front-door sequence.
- Collision layers: leaves are on 2 when closed and on 16 when open or moving. A leaf stays on 2
  during the 1 s unlock. Pickups, fronts and bodies are on 16. A hiding Shell is on 1, or on 0 when
  hidden. Areas are on 0. Every mesh is on render layer 1.
- Creak pitch: quick = creak_pitch, slow close x0.94, shove x0.8 (chase: shove clip 0.9 + splinter).

## Deviations and notes
- `board_rest_points[0]` is board 1. level_art lists the points in the order boards 3, 2, 1.
- The flashlight click on entering a hiding spot is played by the player's
  `flashlight.gd force_off_for_hiding`, not by the hiding spot.
- `hiding_under_bed.tscn` sets `shell_visible = false`. The script default stays true.
- There are extra exports for tuning: timing, sound dB and pitch, `kitchen_front_material`,
  `sfx_enter_shut` and `sfx_exit_shut`.
- `HidingSpot.set_peek_amount` only stores the value, as the spec says.
- The cellar door is a TAP with the prompt "open". Tried by hand it rattles (0.30) and shows
  think_cellar_padlock.
- Inspect props: the origin is on the room face of the wall (level_art A3 face lines). The back
  door faces the room along -Z and has no world collider, so the level wall must close the opening.

## Open issues (other owners)
- The audio file for `door_locked_rattle` is missing (owner SP). Sfx reports the noise without a
  voice.
- The TestCase harness printed TEST PASS after a SCRIPT ERROR stopped a coroutine partway through,
  so a crash can hide behind a pass (owner F).
