# Not a Sound

A short first-person horror game for phones: you are in a dark house with something that hunts by sound.
Godot 4.4, typed GDScript, `mobile` renderer, landscape 1920 x 1080. Made to be opened, edited and played
in **Xogot** on iPhone / iPad.

Design and specs live in `docs/` (not game content; it holds a `.gdignore`): `docs/DESIGN.md` and
`docs/specs/` (brief, tech, sound, level_art). `tools/` is the sound-effect pipeline (also `.gdignore`d).

## Open and run

- **Xogot**: open the `projects/not-a-sound` folder as a project and press Play. The main scene is
  `res://scenes/main.tscn`. Nothing else is needed.
- **Desktop Godot 4.4**: `godot --path projects/not-a-sound` (editor) or
  `godot --path projects/not-a-sound res://scenes/main.tscn` (play). Keyboard fallback for testing:
  WASD move, hold right mouse + move = look, `E` interact (hold = slow), left Ctrl fire, `R` reload,
  `C` crouch, `Shift` sprint, `F` flashlight, `Q` pistol, `Esc` pause, `V` peek, `Space` hold breath,
  `X` exit hiding. A left click also works on the touch HUD.
- First headless use: `godot --headless --path projects/not-a-sound --import`.

Exported builds: the sound manifest `assets/audio/sfx_manifest.json` is a plain JSON file, so the export
preset needs `*.json` in its **non-resource include filter** (Resources tab). Running inside Xogot or the
editor needs nothing.

## Tests

Each package has a headless test scene in `scenes/test/` that prints `TEST PASS: <name> (<n> checks)` or
one `TEST FAIL: <label>` line per failed check and exits 0 / 1:

```
godot --headless --fixed-fps 60 --path projects/not-a-sound res://scenes/test/test_foundation.tscn
godot --headless --fixed-fps 60 --path projects/not-a-sound res://scenes/test/test_integration.tscn
godot --headless --path projects/not-a-sound --quit-after 120      # boot smoke test of main.tscn
```

`test_integration` plays the whole loop twice; until every package is merged it lists the missing scenes
as failures. On the phone, a test scene run from Xogot is a sandbox: the touch HUD is added so you can
drive it by thumb.

Lint and format (CI runs these from the repo root):

```
gdformat projects/not-a-sound
gdlint projects/not-a-sound
```

## Audio buses

`default_bus_layout.tres` is generated from sound.md section 1. To rebuild it after a change:
`godot --headless --path projects/not-a-sound res://scenes/tools/build_bus_layout.tscn`.

## 3D physics layers

| # | Name (bit) | On it |
|---|---|---|
| 1 | `world` (1) | Static geometry that blocks bodies, sight and bullets; the navmesh bake reads it |
| 2 | `doors` (2) | Door leaves while closed / locked |
| 3 | `player` (4) | Player body |
| 4 | `stalker` (8) | Stalker body |
| 5 | `interactables` (16) | Interact-only colliders; never block movement |
| 6 | `rooms` (32) | `RoomVolume` areas (reverb + room lookup) |
| 7 | `hazards` (64) | `HazardZone` areas |

| Who | `collision_layer` | `collision_mask` |
|---|---|---|
| Static world body | 1 | 0 |
| Door leaf: closed or locked / opening, open / broken | 2 / 16 / 0 | 0 |
| Player | 4 | 11 (world + doors + stalker) |
| Stalker | 8 | 0 |
| Interact-only collider | 16 | 0 |
| `RoomVolume` | 32 | 0 |
| `HazardZone` | 64 | 4 for `dark_zone`, else 0 |
| Trigger areas (exit threshold) | 0 | 4 |
| Interaction ray / cone line of sight | - | 19 |
| Line of sight (sight, attack, gun, peek) | - | 3 |
| Surface probe ray / hazard point query | - | 1 / 64 |
| Stalker `DoorRay` | - | 2 |
| `NavigationMesh.geometry_collision_mask` | - | 1 |
| Pooled `AudioStreamPlayer3D.area_mask` | - | 32 |

## 3D render layers

| # | Name | Meshes on it |
|---|---|---|
| 1 | `dynamic` | Stalker, doors, drawers, pickups, notes, hiding-spot doors, debris, freed boards, particles |
| 2-12 | one per room, in `Ids.ROOMS` order: `utility_room`, `kitchen`, `living_room`, `foyer`, `hallway`, `bathroom`, `child_bedroom`, `master_bedroom`, `study`, `cellar_stairs`, `cellar` | That room's floor, ceiling, props, fixtures and its visual half of every wall |
| 13 | `porch_backdrops` | Porch and backdrops |
| 14 | `viewmodel` | Hands, torch, pistol |
| 15 | `hidden_from_player` | Front of the hiding spot the player is in (the player camera does not draw it) |

Room bulbs light their own room's layer + layer 1; the flashlight, player glow, muzzle flash and title
glow light all layers; the hand fill light only layer 14; the porch light layers 13, 1 and `foyer`.
In code these numbers live only in `Ids.room_render_layer()`, `Ids.render_bit()` and `Ids.RENDER_*`.

## Editing the house

`scenes/level/house.tscn` was generated once by `scenes/tools/build_house.tscn` and is from then on an
ordinary scene: open it in Xogot and edit it by hand. The file is the source of truth; do not run the
builder again (it refuses to overwrite without `-- --force`, which would throw away hand edits).

- Move, add or remove props, lights, hazards and points as normal nodes. Keep each interactable's
  `instance_id` and each point's name: game logic finds them by those ids (`Level.get_by_id`,
  `Level.get_point`).
- Room meshes go on their room's render layer, moving things on layer 1 (tables above).
- To try late parts of the game, run `house.tscn` directly with its `debug_start` set to
  `after_breakout`, `armed` or `finale`; it is ignored when the house is loaded by the main scene.
- Tunable look values (pixel rows, vertex snap, colour levels, fog...) are in `assets/look/look.tres`.
