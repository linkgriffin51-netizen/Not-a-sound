# Build note: stalker (tech.md 10.5, owner S)

## Files
- `scenes/stalker/stalker.tscn`: Stalker (CharacterBody3D, group `stalker`, about 408 triangles).
  Children: Body, Visual (the Hips/Spine/Chest/Neck/Head and arm/leg rig), NavAgent, DoorRay,
  Senses, Locomotion, Brain (Dormant, Breakout, Patrol, Investigate, Search, Chase, Attack,
  Stagger, Retreat), Audio.
- `scripts/stalker/`: stalker.gd (`class_name Stalker`, extends StalkerBase), stalker_brain,
  stalker_state, stalker_senses, stalker_locomotion, stalker_audio, stalker_visual; `states/state_*.gd`.
- Tests: `scenes/test/test_stalker.tscn`, `scripts/test/test_stalker.gd` and `test_stalker_cases.gd`
  (365 checks; run with `--fixed-fps 60`).
- Render: `tools/render/render_stalker.gd` (SceneTree script; `-- --out=<dir>`).

## Contract (StalkerBase)
- Signals: state_changed, sub_step_changed, heard_noise(event, perceived), noticed_player, was_hit.
- force_state data keys: `target`, `spot`, `duration` (search also takes `room`).

## Verification pass: fixes
- Dormant (S1) and Breakout ignore the bank smash's own noise. They match on the Interactable
  `instance_id == piggy_bank` or `Level.get_by_id(&"piggy_bank")`, not the node name. The test now
  uses the real order: play_noise, then set_flag.
- `heard_noise` is now emitted by senses for every noise it hears (it was never emitted before).
  While deaf it is emitted only for a house-wide noise in retreat.
- Search: force_state now takes `target` and resolves the room with `Level.room_at`. An entry noise
  in the searched room (one not from the player's own spot) re-targets through investigate.
  The inspect close breath fades out over `breath_close_out_s` (0.8 s), as in sound.md.
- Retreat takes a `duration` override.
- The S6 way out uses the gait and anim for `s6_speed`.
- The nest-return order is not given, or is cleared on entering patrol, once `nest_return_done` is set.
- Visual: shoulder angles are added to the trunk lean, so the arms had hung backward and pointed down.
  They were re-tuned: walk 28, walk_alert 32, prowl 45, run 130, grab 80/115/135.
  The renders now show the arms forward.
- Tests added: all 21 Appendix A hook defaults and strides, heard_noise perceived value, no stir on
  the bank smash, and a later search (`target` key, entry noise, inspect order, gasp leading to heard_breath).

## Deviations (from the builder, kept)
- The test is split into two files (line limit), and nodes are typed `Array[Node]`.
- `move_to` returns bool. A `door_facing_deg` helper.
- Door check is off during breakout. Brain `start_state = &""` means no state runs until one is forced.
  There is a `pause_here` helper.

## Known gaps / unverified
- (Fixed in integration: an inspect that ends early drops its pending palm and weight shift.)
- `_has_mesh` checks for nav regions, not polygon count.
- A lure arrival calls `burst()` directly.
- The P1 doorway head-dip is not implemented.
- The face seam (0.004 m) is sub-pixel at range.
- Renders were made under lavapipe only, not checked on a device.

## Integration notes
- house_level `_preset_after_breakout` sets `bank_smashed`. This starts breakout (cue s2_started)
  just before `_place_stalker` forces patrol.
- `_preset_finale` gives the crowbar before setting `nest_return_done`; patrol enter clears the
  pending order.
- house.tscn horseshoe_points: patrol_hallway_2, patrol_kitchen_1, patrol_living_room_2.
