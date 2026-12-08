# Build notes: level

Built by two coders (props; everything else), then independently verified and repaired. The specs in
docs/specs stay the source of truth.

## Rebuilding house.tscn

- `godot --headless --path projects/not-a-sound res://scenes/tools/build_house.tscn -- --force --strict`
  (wrap in the shared flock and a timeout). Exit 0; `--strict` fails on any placeholder. Without
  `--force` it refuses, exits 1 and leaves the file untouched. The build is deterministic (same md5 on a
  rerun). Once the owner hand-edits house.tscn in Xogot, the file is the source of truth.
- Placeholders: none. All 109 instanced scenes (props, doors, interactables, stalker, player) exist.
- After saving, the builder strips the property lines `pack()` wrote into instance blocks that it did not
  set itself (16 lines: the stalker's PackedFloat32Array tuning and the CPUParticles `spread` of Rain and
  Dust). A hand save in Xogot may write them back and freeze the stalker's tuning in the level.

## What others rely on

- Node tree as tech.md 7: `Rooms/<room_id>/{Shell, Props, Interactables, Lights, Audio, Volume, Points}`,
  `Doors/door_*`, `Openings`, `Hazards/<id>`, `Porch` (hidden until `front_door_started`),
  `Backdrops` (+ `Lightning`, a plain Node), `CeilingDust`, `Points` (incl. `title_camera`), `Stalker`,
  `Player`. Ids are node names; emitters are `Rooms/<room>/Audio/emit_*`.
- HouseLevel API: `is_title_mode()`, `get_title_camera()`, `is_direct_run()` (current_scene == self),
  `apply_debug_start(preset)`, `nav_bake_ms`, static `fill_environment(env, look, brightness)`. Title
  mode whenever `Game.state` is title; play mode on `state_changed` to playing. A direct run adds
  `Main.HUD_SCENE` on a CanvasLayer `DirectRunHud` (export `add_hud_in_direct_run`).
- Stalker `horseshoe_points` = patrol_hallway_2, patrol_kitchen_1, patrol_living_room_2.
- Props: one scene per A4 solid prop id in `scenes/level/props/`, modelled at the id's FIRST A4
  placement (yaw 0 reproduces it), so a prop's front is not always local -Z (A0); the front sides are
  listed in the test spec / props list. Kitchen Chair B and the study desk chair are `chair_wood` rolled
  90 degrees (roll in the layout, not the scene). Prop meshes are layer 1 in the scenes; HouseLevel moves
  every mesh below `Rooms/<room>/Props` to the room's layer at run time.

## Deviations from the spec

- Files not in tech.md 2: `scripts/tools/house_layout_items.gd` (HouseLayoutItems), `scripts/tools/
  house_builder.gd` (HouseBuilder), `scripts/test/test_level_spec.gd` (part two of the test, preloaded by
  test_level.gd) - all splits for gdlint's 1000-line limit. `tools/render/render_level.gd` (render
  harness) and `render_level_props.gd` (props coder's) are tools, not game content.
- house.tscn is saved by Godot as format=4 (merged ArrayMesh data in base64); the format=3 rule is for
  hand-written files.
- Merged meshes (mesh budget, tech.md 9): the 12 visual treads, each window's boards + night gap, each
  doorway's trim, the child's shelf (plank + 2 brackets) and the nest heap (mattress + 3 rag boxes).
  These move in Xogot but cannot be resized through `Mesh.size`.
- Budget item 14 counts visible meshes: 595 visible of 845 MeshInstance3D; ceiling_bulb.tscn carries all
  7 fixture variants (30 meshes per bulb, 23 hidden). The 11-light count leaves out the Player's lights.
- Materials A4 does not name, chosen here: shelf plank `furniture_wood`, brackets `metal_rust`, nest
  mattress `fabric_bed`.
- Props: triangle counts above A4's 12-60 target on chair_wood, rocking_chair (72), bed_master (86),
  kitchen_counter, bed_child (62); props with two heights (sofa, armchairs, rocking_chair, toilet,
  tv_cabinet) use two collider boxes; the fireplace collider includes the chimney breast to the ceiling.
- Test 16's "loaded through Main" case adds the house under the test node instead of loading main.tscn.
  The test calls `Sfx.stop_all(0.0)` after freeing each house and waits 250 ms of real time before
  quitting, so audio playbacks are released before exit.

## Verification pass (this pass)

- Every prop placement checked against A4 collider box by box (x/z extent, top, bottom on the floor,
  yaw + 0 or 2-8 degree jitter): all 46 match. Added to the test (test_level_spec.gd) together with the
  door park sides (A2), hiding body sizes, note positions, full hazard rectangles and dark-zone boxes,
  point positions and yaws (A6.1/A6.2) and emitter mode/interval/volume/fades (sound.md 9.2). 1304
  checks pass.
- Fixed: the P0 shelf that carries the piggy bank was missing (the bank floated on the wall); the P0
  heap on the nest was missing. Both are now built (HouseLayout.DECO_BOXES).
- Rendered on lavapipe (`tools/render/render_level.gd`): plans of both floors match A1.2 / A1.3; every
  room reads as itself; the torch-lit views are dark but readable.

## Unfinished / not verified

- P1 not built: deco quads and boxes (curtains, scribbles, stains, pictures, pipes, chandelier, ...),
  porch roof/posts/steps, V2 scratch decals (HouseLevel shows `kitchen/Props/ScratchV2*` on `s2_burst`,
  none exist), kitchen tile band, skirting and face trims, window reveals, rain streaks on window_utility.
- Lightning (P1) and CeilingDust (P1) are wired but not exercised by a test.
- Not run in Xogot or on a phone; not run through Main's reload loop (integration).
- `--quit-after` runs of house.tscn end with "N resources still in use at exit": only audio streams
  (emitter and bed loops) are held - audio_runtime / engine shutdown, not the level.
