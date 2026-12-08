# NOT A SOUND - Technical Architecture (v1.1)

Author: Technical Director. This document owns code architecture, file tree, APIs and work packages.
Numbers, ids and rules come from `brief.md` (Game Director, v1.1) and are only repeated here where code
needs a name for them. Floor plan, props, materials and look values come from `level_art.md`. Bus names,
effect values, mix values, fade times and every sound group come from `sound.md` / `sfx_manifest.json`.
Where this file says "(sound.md)" or "(level_art.md)" the value is read from there, never invented; where
a default value is printed next to an export it is a copy of that document's value and that document wins.
What changed since v1 is listed in section 12.

Project root: `projects/not-a-sound/` (all `res://` paths below are relative to it). Engine: Godot 4.4.1,
GDScript only, static typing everywhere, `mobile` renderer.

---

## 0. Ground rules for every coder

1. **Cross-package rule.** There are nine packages. `foundation` is built first, then `look`, then seven at
   the same time: `audio_runtime`, `player`, `gun`, `interactables`, `stalker`, `level`, `ui`.
   A script may reference by `class_name` only: Godot built-ins, classes owned by `foundation` (section 3),
   and classes of its own package. A scene may reference by path (`ExtResource`) only files of its own
   package, of `foundation`, and of `look` (materials, textures, effect scenes - they all exist before the
   seven start). Nothing else names a class or loads a file of another package; everything that crosses
   a package boundary goes through a foundation-owned autoload, a foundation-owned base class
   ("contract"), or a signal on one of those. The one exception is the house builder of `level`, which
   instances other packages' scenes by path and leaves placeholders while they are missing (section 7).
2. **Input rule.** Nothing inside the 3D world reads input events (`_input`, `_unhandled_input`, `Input.*`).
   World code reads the `Controls` autoload only. Touch lives in the HUD; a keyboard/mouse fallback lives
   inside `Controls`; tests drive `Controls` directly.
3. **Sound rule.** Outside package `audio_runtime`, no script or scene contains an `AudioStreamPlayer*`.
   Every sound goes through `Sfx` (or an `SfxEmitter3D` node - a foundation class - placed in a scene).
   A sound the player causes is played with `Sfx.play_noise(...)` so the stalker hears it. Every sound hook
   is an exported `StringName` property whose name starts with `sfx_` (group name) or `sfxp_` (group prefix
   completed with a surface id); its default value is the group name from `sound.md` Appendix A. The audit
   tool (4.13) walks these properties. How a sound is layered, pitched, timed and levelled is sound.md's
   (its sections 3-11); this file only names who plays it and through which call.
4. **Scenes are real.** Node trees live in `.tscn` files (hand-written `format=3`, or saved by a headless
   builder scene - Godot then writes the file, which guarantees valid ids). Code may add nodes at runtime
   only for pooled audio voices, HUD noise-ring pulses and the level instance swap in `Main`; effects are
   real `FxBurst` nodes placed in the scene that triggers them (5.9).
   Tunables are `@export` with the owning document's value as the default. A number used by one package is
   an export in that package; a number used by several packages is a constant in `Balance` (3.1); a look
   value the owner tunes on the phone is a field of `LookSettings` (3.12).
5. **Conventions.** Metres, seconds, degrees in exports (convert to radians in code). +Y up, a scene's
   forward is local -Z (the stalker model too: its face looks along -Z), scene origins sit on the floor.
   Ground-floor walking surface is y = 0. Files `snake_case`, classes `PascalCase`, signals past tense.
   gdlint (CI lints every tracked `.gd`): 120 columns, 1000 lines per file (aim for under 350), at most
   6 `return`s per function, prefix unused parameters with `_`, and members in this order in every file:
   `class_name` / `extends`, signals, enums, constants, `@export` variables, public variables, private
   (`_`) variables, `@onready` variables, functions. The class listings in section 3 are in that order.
   gdlint's default of 20 public methods per class is too low for the autoloads and contracts, so the
   first commit of `foundation` adds the line `max-public-methods: 40` to the repo-level `gdlintrc`
   (the only file outside `projects/not-a-sound/` that this project touches). Run before finishing:
   `gdformat projects/not-a-sound && gdlint projects/not-a-sound`.
   If gdformat cannot parse a construct (typed `Dictionary[K, V]`, `@export_tool_button`), do not use it.
6. **Time and pause.** Gameplay logic runs in `_physics_process` (60 Hz). `reading` and `paused` set
   `get_tree().paused = true`; world nodes keep the default process mode (pausable). Use
   `get_tree().create_timer(t, false)` (second argument `false` = stops while paused) or accumulate delta.
   Never use wall-clock time for gameplay.
7. **Headless facts.** `godot --headless` has no renderer, but it does parse and validate shader code: a
   broken `.gdshader` prints `SHADER ERROR` as soon as a material using it is loaded and put on a visible
   node, so shader syntax and uniform names are checked headless (section 8). What headless cannot
   check is the translation to the device's graphics API and how the picture looks - that is the owner's
   first run in Xogot. Always run `godot --headless --path projects/not-a-sound --import` once before any
   other headless command (it builds the `class_name` cache, `.uid` files and imports audio/textures).
   Commit `*.import` and `*.uid` files; never commit `.godot/`. After a `--import` run `git status` must
   show no changed or new `*.import` file (if it does, commit them - they are generated, never hand-written).
8. **End-state rule.** After `Game.player_escaped`, and from `Balance.DEATH_CUT_S` after
   `Game.player_died`, nothing in the world thinks or makes a sound until the next run: the stalker stops
   its brain and its audio, the player stops its sound components, emitters stop, and the audio backend
   refuses every clip that is not on an end-state bus (4.6). Each package implements its own half.

---

## 1. Project settings (`project.godot`, owned by `foundation`)

Copy `templates/starter` to `projects/not-a-sound`, then set exactly:

| Section | Key | Value | Why |
|---|---|---|---|
| application | `config/name` | `"Not a Sound"` | brief 1 |
| application | `run/main_scene` | `"res://scenes/main.tscn"` | |
| application | `config/features` | `PackedStringArray("4.4", "Mobile")` | |
| application | `config/icon` | `"res://icon.svg"` | |
| application | `boot_splash/bg_color`, `boot_splash/show_image` | `Color(0, 0, 0, 1)`, `false` | black boot |
| display | `window/size/viewport_width` / `viewport_height` | `1920` / `1080` | reference canvas |
| display | `window/stretch/mode` | `"canvas_items"` | UI at native sharpness; the 3D world is low-res through a SubViewport that `Main` sizes in whole device pixels (3.10) |
| display | `window/stretch/aspect` | `"expand"` | wide phones get extra width (19.5:9 gives 2340 x 1080), an iPad gets extra height (1920 x 1440); never bars |
| display | `window/handheld/orientation` | `4` (sensor landscape) | both landscape directions |
| display | `window/ios/hide_home_indicator`, `window/ios/suppress_ui_gesture` | `true` (defaults; do not change) | edge swipes need two tries, so the bottom-corner buttons are safe |
| input_devices | `pointing/emulate_touch_from_mouse` | `true` | desktop mouse drives the touch HUD (repo rule) |
| input_devices | `pointing/emulate_mouse_from_touch` | `true` (default) | menu `Button`s work by touch |
| rendering | `renderer/rendering_method`, `renderer/rendering_method.mobile` | `"mobile"` | |
| rendering | `textures/vram_compression/import_etc2_astc` | `true` | |
| rendering | `environment/defaults/default_clear_color` | `Color(0, 0, 0, 1)` | the world's own background colour is set on its `Environment` (section 8) |
| rendering | `lights_and_shadows/positional_shadow/atlas_size` and `.mobile` | `1024` | one shadow caster (level_art B2.2) |
| rendering | `lights_and_shadows/positional_shadow/atlas_quadrant_0_subdiv` | `1` (one shadow per quadrant) | the flashlight gets a whole 512 x 512 quadrant instead of a 256 px slot. The same two values are set on `WorldViewport` itself (3.10), which is the viewport that actually renders the world |
| rendering | `lights_and_shadows/positional_shadow/soft_shadow_filter_quality` and `.mobile` | `0` (hard) | cheap, crisp |
| physics | `common/physics_ticks_per_second` | `60` | |
| navigation | `3d/default_cell_size`, `3d/default_cell_height` | `0.1`, `0.1` | must equal the NavigationMesh values (section 6) |
| navigation | `world/map_use_async_iterations` | `false` | the navigation map is updated in step with the physics frame, so a path asked for right after the bake is valid (section 6) |
| audio | `buses/default_bus_layout` | `"res://default_bus_layout.tres"` | built from sound.md section 1 |
| audio | `general/ios/session_category` | `3` (Playback) | exported builds play with the ringer switch off. Inside Xogot the host app decides; tell the owner to use headphones with the ringer on |
| debug | `gdscript/warnings/untyped_declaration` | `1` (warn) | static typing |
| importer_defaults | `texture` | `{"compress/mode": 0, "mipmaps/generate": false, "detect_3d/compress_to": 0}` | every PNG imports lossless, without mipmaps, and "detect 3D" can never re-import it as VRAM-compressed when Xogot shows it on a mesh (level_art B2.2). With this default no `.import` file is ever written by hand |
| shader_globals | `psx_snap_rows` | `{ "type": "float", "value": 180.0 }` | section 8; runtime value comes from `LookSettings.snap_rows` |
| shader_globals | `psx_affine_amount` | `{ "type": "float", "value": 0.0 }` | section 8; runtime value from `LookSettings.affine_amount` |

Do not set a custom theme in project settings, an `[input]` action map, or Jolt physics (default Godot
Physics 3D is used).

**Autoloads** (this order; later ones may use earlier ones in `_ready`, never the reverse):

```
Settings="*res://autoload/settings.gd"
Controls="*res://autoload/controls.gd"
Inventory="*res://autoload/inventory.gd"
NoiseBus="*res://autoload/noise_bus.gd"
Level="*res://autoload/level.gd"
Sfx="*res://autoload/sfx.gd"
Game="*res://autoload/game.gd"
```

(The noise autoload is `NoiseBus` because `Noise` is an engine class. Autoload scripts have no `class_name`.)

**3D physics layers** (`layer_names/3d_physics/layer_N`), bit value in brackets:

| # | Name | On it | 
|---|---|---|
| 1 | `world` [1] | All static geometry that blocks bodies, sight and bullets: floors, walls, stair ramp, solid props, hiding-spot shells, threshold strips. Ceilings are meshes without colliders and the porch has no collider at all (level_art A3). The navmesh bake reads this layer, and only under the `Rooms` node |
| 2 | `doors` [2] | Door leaves while `closed` / `locked` |
| 3 | `player` [4] | Player body |
| 4 | `stalker` [8] | Stalker body |
| 5 | `interactables` [16] | Interact-only colliders (`StaticBody3D`): drawer fronts, pickups, notes, switches, the bank, boards, open door leaves. Never block movement |
| 6 | `rooms` [32] | `RoomVolume` areas (reverb + room lookup) |
| 7 | `hazards` [64] | `HazardZone` areas |

| Who | `collision_layer` | `collision_mask` |
|---|---|---|
| Static world body | 1 | 0 |
| Door leaf: closed or locked / opening, open / broken | 2 / 16 / 0 | 0 |
| Player `CharacterBody3D` | 4 | 11 (world + doors + stalker) |
| Stalker `CharacterBody3D` (moved kinematically, section 6) | 8 | 0 |
| Interact-only collider | 16 | 0 |
| `RoomVolume` (`monitoring = false`) | 32 | 0 |
| `HazardZone` (`monitoring` only for `dark_zone`) | 64 | 4 for `dark_zone`, else 0 |
| Trigger areas (exit threshold) | 0 | 4 |
| Interaction ray / cone line-of-sight | - | 19 (world + doors + interactables) |
| Line of sight: stalker sight, attack, gun, peek, "saw you go in" | - | 3 (world + doors) |
| Surface probe ray / hazard point query | - | 1 / 64 (areas) |
| Stalker `DoorRay` | - | 2 |
| `NavigationMesh.geometry_collision_mask` | - | 1 |
| Every pooled `AudioStreamPlayer3D.area_mask` | - | 32 (default is 1 - must be changed) |

**3D render layers** (`layer_names/3d_render/layer_N`; copy of level_art B2.3 plus layer 15). They decide
which light reaches which mesh, so an unshadowed bulb never shines through a wall:

| # | Name | Meshes on it |
|---|---|---|
| 1 | `dynamic` | Stalker, doors, drawers, cabinets, pickups, notes, hiding-spot doors, debris that appears, freed boards, particles |
| 2-12 | the room ids in `Ids.ROOMS` order: `utility_room`, `kitchen`, `living_room`, `foyer`, `hallway`, `bathroom`, `child_bedroom`, `master_bedroom`, `study`, `cellar_stairs`, `cellar` | Floor, ceiling, props and fixtures of that room, and that room's visual half of every wall (a wall between two rooms is one collider and two visual halves, each in its own room's finish - level_art B1.3). Threshold strips and the trim and reveals of doorways are on both rooms' layers |
| 13 | `porch_backdrops` | Porch and backdrops |
| 14 | `viewmodel` | Hands, torch, pistol |
| 15 | `hidden_from_player` | The front of the hiding spot the player is inside (5.6). The player camera's `cull_mask` excludes this layer; the title camera's does not |

| Light | `light_cull_mask` |
|---|---|
| Room bulb, furnace glow, stair slit | own room's layer + layer 1 |
| Flashlight, player glow, muzzle flash, title-camera glow | all layers |
| Hand fill light (level_art B5.2) | layer 14 only |
| Porch light | layers 13, 1 and `foyer`'s layer (the cold light that floods the foyer floor, level_art A6.3 S7) |

`Ids.room_render_layer(room_id)`, `Ids.render_bit(layer)` and the `Ids.RENDER_*` constants (3.1) are the only place these numbers live in code.

**Input approach.** Touch first: `InputEventScreenTouch` / `InputEventScreenDrag` are handled only by the
HUD's `TouchControls` (multi-touch, section 5.8) which writes into `Controls`. Keyboard/mouse fallback,
for desktop testing only, is implemented inside `Controls` with raw key checks (no InputMap entries):
WASD move, hold right mouse button + move = look, `E` interact (hold = slow), left Ctrl fire, `R` reload,
`C` crouch, `Shift` sprint, `F` flashlight (hold = swap), `Q` pistol, `Esc` pause, `V` peek, `Space` hold
breath, `X` exit hiding. Because `emulate_touch_from_mouse` is on, a left click also works on the touch HUD.

---

## 2. File tree

Owner tags: **F** foundation, **K** look, **A** audio_runtime, **P** player, **G** gun, **I** interactables,
**S** stalker, **L** level, **U** ui, **SP** sound pipeline (not a coding package). One owner per file.

```
project.godot                              F  settings above
default_bus_layout.tres                    F  generated from sound.md by scenes/tools/build_bus_layout.tscn
icon.svg                                   F  plain dark icon
README.md                                  F  how to open, run, test; layer tables; edit workflow for the house
(repo root) gdlintrc                       F  one added line: max-public-methods: 40

autoload/settings.gd                       F  options, persisted to user://settings.cfg
autoload/controls.gd                       F  input state (move, look, actions) + keyboard fallback
autoload/inventory.gd                      F  items and counts
autoload/noise_bus.gd                      F  noise events + the hearing formula
autoload/level.gd                          F  registry of rooms, doors, lights, spots, hazards, points; room graph
autoload/sfx.gd                            F  manifest, group picking, fallbacks, noise emission; forwards playback to the backend
autoload/game.gd                           F  game state, flags, menace, objectives, cues, win/lose flow

scripts/core/ids.gd                        F  Ids: every canonical id from brief 4 as StringName constants
scripts/core/balance.gd                    F  Balance: numbers shared by more than one package
scripts/core/game_text.gd                  F  GameText: notes, objectives, thoughts, prompts, tutorials, screen lines
scripts/core/look_settings.gd              F  LookSettings (Resource): the owner-tunable look values (3.12)
scripts/core/noise_event.gd                F  NoiseEvent (RefCounted)
scripts/core/sfx_clip.gd                   F  SfxClip (RefCounted): one manifest entry
scripts/core/sfx_backend.gd                F  SfxBackend: abstract playback engine the Sfx autoload drives
scripts/core/sfx_emitter_3d.gd             F  SfxEmitter3D: level-placed loop / random one-shot emitter (calls Sfx only)
scripts/core/fx_burst.gd                   F  FxBurst: one-shot particle burst with play()
scripts/core/interactable.gd               F  Interactable: base of everything the INTERACT button can target
scripts/core/door_base.gd                  F  DoorBase contract
scripts/core/light_base.gd                 F  LightBase contract
scripts/core/hiding_spot_base.gd           F  HidingSpotBase contract
scripts/core/hazard_zone.gd                F  HazardZone: creaky_board, creaky_tread, debris_patch, dark_zone
scripts/core/room_volume.gd                F  RoomVolume: room id, reverb, ambience layers, point test
scripts/core/room_opening.gd               F  RoomOpening: doorless connection between two rooms
scripts/core/floor_surface.gd              F  FloorSurface: StaticBody3D with a surface id
scripts/core/surface_probe.gd              F  SurfaceProbe: floor surface + hazard under a point
scripts/core/player_base.gd                F  PlayerBase contract
scripts/core/stalker_base.gd               F  StalkerBase contract
scripts/core/main.gd                       F  Main: world viewport sizing, look globals, level load / reload
scripts/test/test_case.gd                  F  TestCase: headless assertion harness + phone sandbox
scripts/test/test_foundation.gd            F
scripts/test/test_integration.gd           F  full-loop smoke test (section 11)
scripts/tools/build_bus_layout.gd          F  writes default_bus_layout.tres
assets/look/look.tres                      F  the LookSettings instance, defaults = level_art B2

assets/shaders/psx_common.gdshaderinc      K  the whole surface shader: uniforms, vertex snap, UV modes, grime, cut-out
assets/shaders/psx_lit.gdshader            K  lit, opaque (optional hard cut-out), back faces culled
assets/shaders/psx_lit_double.gdshader     K  the same, drawn on both faces
assets/shaders/psx_lit_blend.gdshader      K  lit, alpha-blended, both faces (window glass)
assets/shaders/psx_unlit.gdshader          K  unshaded, opaque (night gaps, backdrops, grate, lit bulbs, lens, specks)
assets/shaders/psx_unlit_blend.gdshader    K  unshaded, alpha-blended, both faces (rain, light strip)
assets/shaders/psx_unlit_add.gdshader      K  unshaded, additive, both faces (muzzle flash)
assets/shaders/post_retro.gdshader         K  canvas_item: ordered dither + colour depth
assets/materials/post_retro.tres           K  ShaderMaterial for the world view
assets/materials/<material_id>.tres        K  the material library: the 85 ids of level_art B1.3 (section 8)
assets/textures/<texture_name>.png         K  world textures of level_art B1.2, generated
assets/ui/icons/*.png, assets/ui/overlays/*.png   K  UI textures of level_art B6.7, generated (overlays/ also holds ui_paper)
scenes/fx/<fx_id>.tscn                     K  effect scenes, root script FxBurst (5.9)
scripts/tools/build_textures.gd            K  generates every PNG (GDScript Image API; recipes from level_art B1.2 / B6.7)
scenes/tools/build_textures.tscn           K
scripts/test/test_look.gd                  K
scenes/test/test_look.tscn                 K

scripts/audio/audio_runtime.gd             A  AudioRuntime (extends SfxBackend): pools, voices, loops, occlusion routing, end-state gate
scripts/audio/sfx_voice.gd                 A  SfxVoice: one playing sound (handle, player node, fades, follow target)
scripts/audio/audio_director.gd            A  reacts to Game / Level / player / stalker signals; owns the parts below
scripts/audio/bus_mixer.gd                 A  hiding muffle, ducks, rain bus states, death / escape silences
scripts/audio/ambience_layers.gd           A  per-room 2D loop layers with crossfade, house settling
scripts/audio/tension_layer.gd             A  drone layers and stingers driven by stalker state
scripts/audio/heartbeat.gd                 A  heartbeat
scripts/audio/thunder.gd                   A  thunder scheduler + hearing mask (P1)
scripts/tools/audit_sfx.gd                 A  manifest and sound-hook audit
scripts/test/test_audio_runtime.gd         A

scripts/player/player.gd                   P  Player (extends PlayerBase): wiring, flags, yaw
scripts/player/player_head.gd              P  pitch, head bob, screen shake, recoil
scripts/player/player_movement.gd          P  movement states, crouch, sprint, stamina, winded
scripts/player/player_footsteps.gd         P  stride counter, surface probe, hazard entry, footstep + creak noises
scripts/player/player_interaction.gd       P  targeting, tap / hold logic, busy
scripts/player/viewmodel.gd                P  left hand + torch model: poses, sway, bob, visibility
scripts/player/flashlight.gd               P  battery, swap, low stutter, proximity flicker, forced off
scripts/player/player_hiding.gd            P  enter / exit / peek, view limits
scripts/player/player_breath.gd            P  breath meter, gasp, retriggered breathing one-shots
scripts/player/player_death.gd             P  death camera
scripts/test/test_player.gd                P

scripts/gun/pistol.gd                      G  Pistol: draw, fire, aim assist, dry fire, reload, casing, right-hand poses
scripts/gun/muzzle_flash.gd                G  0.08 s light + 0.05 s sprite
scripts/test/test_gun.gd                   G

scripts/interactables/door.gd              I  Door (extends DoorBase): quick / slow, lock, shove, light strip
scripts/interactables/front_door.gd        I  FrontDoor (extends DoorBase): boards, deadbolt, drag, exit trigger
scripts/interactables/cellar_door.gd       I  CellarDoor (extends DoorBase): padlock rattle, S1 jolt, S2 blows and burst
scripts/interactables/storage.gd           I  Storage: drawer / cabinet, quick / slow, owns its pickups
scripts/interactables/pickup.gd            I  Pickup: item into Inventory
scripts/interactables/note.gd              I  Note: opens the reading screen
scripts/interactables/light_switch.gd      I  LightSwitch (extends LightBase)
scripts/interactables/ceiling_bulb.gd      I  CeilingBulb: OmniLight3D + fixture mesh, flicker, flutter, dip, burst
scripts/interactables/hiding_spot.gd       I  HidingSpot (extends HidingSpotBase): door animation, sounds, tear-open
scripts/interactables/breakable.gd         I  Breakable: piggy_bank
scripts/interactables/inspect_prop.gd      I  InspectProp: thought line (+ optional rattle)
scripts/test/test_interactables.gd         I

scripts/stalker/stalker.gd                 S  Stalker (extends StalkerBase): wiring, config exports
scripts/stalker/stalker_brain.gd           S  state machine host, orders (nest return, door answer), menace numbers
scripts/stalker/stalker_state.gd           S  StalkerState: base class of the nine states
scripts/stalker/states/state_dormant.gd    S  + state_breakout.gd, state_patrol.gd, state_investigate.gd,
                                              state_search.gd, state_chase.gd, state_attack.gd,
                                              state_stagger.gd, state_retreat.gd (one file each)
scripts/stalker/stalker_senses.gd          S  hearing, sight, beam, "saw you go in" memory, bulb killing
scripts/stalker/stalker_locomotion.gd      S  path following, door shoving
scripts/stalker/stalker_audio.gd           S  footsteps per surface from foot plants, breath loops, vocals
scripts/stalker/stalker_visual.gd          S  primitive body (level_art B3.2), stepped poses, foot plants
scripts/test/test_stalker.gd               S

scripts/level/house_level.gd               L  HouseLevel: nav bake, environment, title mode, porch reveal, direct-run / debug start
scripts/level/title_camera.gd              L  title camera drift (level_art A3)
scripts/level/lightning_flash.gd           L  window flicker on the thunder cue (P1)
scripts/level/ceiling_dust.gd              L  V1 dust under its footsteps while the player is in the cellar (P1)
scripts/tools/house_layout.gd              L  HouseLayout: data tables transcribed from level_art.md and sound.md
scripts/tools/build_house.gd               L  builds and saves scenes/level/house.tscn
scripts/test/test_level.gd                 L

scripts/ui/hud.gd                          U  HUD root: visibility rules of brief 9.1
scripts/ui/touch_controls.gd               U  multi-touch router -> Controls, safe area, layout
scripts/ui/touch_button.gd                 U  one on-screen button (action, size, hold)
scripts/ui/touch_stick.gd                  U  floating move stick
scripts/ui/reticle.gd                      U  centre dot / ring / cross, hold ring, noise ring
scripts/ui/prompt_label.gd                 U  interaction prompt
scripts/ui/status_panel.gd                 U  battery, key items, ammo, stamina arc, breath ring
scripts/ui/text_lines.gd                   U  objective, thought and tutorial lines
scripts/ui/vignette.gd                     U  the one vignette: play / hiding / heartbeat pulse
scripts/ui/hiding_overlay.gd               U  slat / vent / under-bed view masks and their peek motion
scripts/ui/screens.gd                      U  screen switching by Game.state, black cover, fades
scripts/ui/title_screen.gd                 U
scripts/ui/pause_screen.gd                 U
scripts/ui/options_panel.gd                U
scripts/ui/note_screen.gd                  U
scripts/ui/death_screen.gd                 U
scripts/ui/escape_screen.gd                U
scripts/test/test_ui.gd                    U

scenes/main.tscn                           F  root scene (3.10)
scenes/audio/audio_runtime.tscn            A  backend scene loaded by Sfx (pools and director as real nodes)
scenes/player/player.tscn                  P
scenes/gun/pistol.tscn                     G
scenes/interactables/door.tscn             I  type door
scenes/interactables/front_door.tscn       I  type front_door
scenes/interactables/cellar_door.tscn      I  type cellar_door
scenes/interactables/drawer.tscn           I  type drawer
scenes/interactables/cabinet.tscn          I  type cabinet
scenes/interactables/pickup_battery.tscn   I  + pickup_ammo.tscn, pickup_pistol.tscn, pickup_key.tscn, pickup_crowbar.tscn
scenes/interactables/note.tscn             I
scenes/interactables/light_switch.tscn     I
scenes/interactables/ceiling_bulb.tscn     I
scenes/interactables/hiding_closet.tscn    I  + hiding_locker.tscn, hiding_under_bed.tscn
scenes/interactables/piggy_bank.tscn       I
scenes/interactables/inspect_window.tscn   I  + inspect_back_door.tscn
scenes/stalker/stalker.tscn                S
scenes/level/house.tscn                    L  generated once by the builder, then hand-editable
scenes/level/props/<prop_id>.tscn          L  one per prop in level_art.md's prop tables
scenes/ui/hud.tscn                         U
scenes/ui/touch_controls.tscn              U
scenes/ui/screens.tscn                     U
assets/ui/theme.tres                       U  built-in font, sizes and colours of level_art B6.1
scenes/tools/build_bus_layout.tscn         F
scenes/tools/build_house.tscn              L
scenes/tools/audit_sfx.tscn                A
scenes/test/test_foundation.tscn           F  + test_integration.tscn
scenes/test/test_<package_id>.tscn         one per package, owned by that package

assets/audio/sfx_manifest.json             SP (foundation copies the spec's file in; the pipeline overwrites it)
assets/audio/sfx/<category>/<id>.wav|.ogg  SP
```

No font files: the UI uses Godot's built-in font through `theme.tres` (level_art B6). No downloaded art:
every PNG comes out of `build_textures.tscn`.

---

## 3. Autoloads and core APIs (all owned by `foundation`, all working, not stubs)

Every signature below is exact. Bodies are the foundation coder's job; behaviour notes are binding.
Base classes ship with a simple working default behaviour so other packages can use them as test doubles
(`PlayerBase.new()`, `DoorBase.new()`...). Listings follow the gdlint member order of ground rule 5.

### 3.1 `Ids`, `Balance`, `GameText`

`Ids` (`class_name Ids`; constants plus the two static helpers below). One `const NAME: StringName = &"id"`
per id in brief 4, named with a kind prefix + upper-case id, plus one `Array[StringName]` per kind:

| Kind | Prefix | Array |
|---|---|---|
| Rooms | `ROOM_` | `ROOMS`, in exactly this order (it fixes the render layers): `utility_room`, `kitchen`, `living_room`, `foyer`, `hallway`, `bathroom`, `child_bedroom`, `master_bedroom`, `study`, `cellar_stairs`, `cellar` |
| Floor surfaces | `SURFACE_` | `SURFACES` |
| Interactable types | `TYPE_` | `TYPES` |
| Hiding kinds | `HIDE_` | `HIDE_KINDS` |
| Zone types | `ZONE_` | `ZONES` |
| Interaction modes | `MODE_QUICK`, `MODE_SLOW` | - |
| Door states | `DOOR_` | `DOOR_STATES` |
| Light states | `LIGHT_` | `LIGHT_STATES` |
| Item ids | `ITEM_` | `ITEMS` |
| Player movement states | `MOVE_` | `MOVE_STATES` |
| Player flags | `PFLAG_` | `PLAYER_FLAGS` |
| Stalker states / sub-steps | `STALKER_` / `SUB_` (`listen`, `inspect`) | `STALKER_STATES` |
| Game states | `STATE_` | `GAME_STATES` |
| Progress flags | `FLAG_` | `PROGRESS_FLAGS` |
| Death causes | `DEATH_` | `DEATH_CAUSES` |
| Control actions | `ACT_` | `ACTIONS` = `interact, fire, reload, crouch, sprint, flashlight, pistol, pause, peek, hold_breath, exit_hide` |
| Cues (below) | `CUE_` | `CUES` |
| Tutorials | `TUT_` | `TUTORIALS` = `tut_move, tut_look, tut_flashlight, tut_crouch, tut_door, tut_sprint, tut_hide, tut_hold_breath, tut_peek, tut_battery_swap, tut_pistol` |
| Physics layer bits | `LAYER_WORLD = 1`, `LAYER_DOORS = 2`, `LAYER_PLAYER = 4`, `LAYER_STALKER = 8`, `LAYER_INTERACTABLES = 16`, `LAYER_ROOMS = 32`, `LAYER_HAZARDS = 64` | - |
| Render layer numbers (section 1) | `RENDER_DYNAMIC = 1`, `RENDER_PORCH = 13`, `RENDER_VIEWMODEL = 14`, `RENDER_HIDDEN = 15` | - |

```gdscript
static func room_render_layer(room_id: StringName) -> int   # 2 + index in ROOMS; 1 for an unknown id
static func render_bit(layer: int) -> int                    # 1 << (layer - 1), for layers / cull masks
```

Instance-id arrays for validation: `DOOR_IDS`, `STORAGE_IDS`, `LIGHT_IDS`, `HIDING_IDS`, `PICKUP_IDS`
(`battery_01`..`battery_04`, `ammo_01`, `ammo_02`, `pistol`, `key_study`, `key_front_door`, `crowbar`),
`NOTE_IDS`, `OTHER_IDS` (`piggy_bank`, `window_utility`, `back_door_utility`). Instance ids are otherwise
written as literals (`&"door_cellar"`). A node's name in the house scene equals its instance id.

Point ids (`Marker3D` names in the house; positions are level_art A6's, the level package creates them):

| Point id | What code uses it for |
|---|---|
| `player_spawn`, `title_camera` | start pose; title view |
| `nest_point`, `retreat_point_1..3` | stalker start, retreats (`retreat_point_3` is at the nest) |
| `patrol_<room_id>_<n>` | patrol points |
| `stair_top_point` | on tread 1 just inside `door_cellar`, on the stairs side (level_art A1.4), room `cellar_stairs`: where it stands for the S2 blows and, once the leaf is gone, in the open doorway until t = 7.0; and where it pauses in S6, facing down the flight |
| `bank_point` | the player's stand point at `piggy_bank`: its first target when S2 recorded no noise |
| `stair_foot_point`, `nest_route_a`, `tool_wall_point` | S6 waypoints; level tests |
| `nest_search_1..4` | the four S6 search wander points of level_art A6.3, numbered in the order that table lists them (all within 3.5 m of the nest) |

**Cues** - one-word broadcast events for scripted sequences, sent with `Game.cue(id)`, received on
`Game.cue_fired`. Anything may listen; only the listed sender fires them.

| Cue id | Sender | Meaning (brief 2.6) |
|---|---|---|
| `s1_stir` | stalker (dormant) | It stirs under the kitchen. `CellarDoor` answers with the padlock swing, leaf jolt, dust and the kitchen light dip |
| `s2_started` | stalker (on `bank_smashed`) | t = 0.0; ambience ducks, emitters stop, thunder and settling held |
| `s2_blow_1`, `s2_blow_2` | stalker | t = 2.5, 4.0. `CellarDoor` plays the blow and jolts; the player's view shakes |
| `s2_burst` | stalker | t = 5.5: `CellarDoor` breaks and plays the burst, kitchen debris appears, `light_kitchen` starts dying; the view shakes |
| `s2_light_burst` | stalker | t = 6.5: `light_kitchen` bursts |
| `s2_emerged` | stalker | t = 7.0: it is loose; ambience duck released, emitters restart |
| `s3_lesson_started`, `s3_lesson_ended` | stalker | S3: it has entered the hidden player's room within 6 m of the spot (or the search started with it already there) / that spot's inspection is over. The HUD pulses HOLD BREATH between the two |
| `first_search_ended` | stalker | S4 begins; `obj_study` |
| `s6_started`, `s6_stair_pause`, `s6_ended` | stalker | nest return |
| `thunder_incoming`, `thunder_started`, `thunder_ended` | audio_runtime | P1; `thunder_incoming` is 0.3 s before the roll |
| `front_door_started` | interactables | the first drag hold on `door_front` has begun: the level shows the porch (light, rain, backdrop) |
| `front_door_opened` | interactables | `door_front` dragged open |

`Balance` (`class_name Balance`, constants only) holds numbers used by more than one package:
`INTERACT_REACH_M = 1.8`, `INTERACT_CONE_DEG = 10.0`, `TAP_MAX_S = 0.3`;
`HEARING_BASE_RADIUS_M = 30.0`, `HOUSE_WIDE_LOUDNESS = 0.85`, `OCCLUSION_SAME_ROOM = 1.0`,
`OCCLUSION_OTHER_ROOM = 0.8`, `OCCLUSION_OTHER_FLOOR = 0.5`, `THUNDER_MASK = 0.5`, `THUNDER_ROLL_S = 4.0`;
`DEATH_WRENCH_S = 0.3`, `DEATH_CUT_S = 0.9`, `DEATH_SILENCE_S = 2.0`, `DEATH_BUTTONS_DELAY_S = 1.5`;
`ESCAPE_FADE_S = 0.5`, `ESCAPE_DOOR_CREAK_S = 4.0`, `ESCAPE_BUTTONS_S = 6.0`;
`KILL_REACH_M = 1.2`, `ATTACK_S = 0.6`; `TEAR_OPEN_S = 1.0` (a hidden kill: from `tear_open()` to death),
`TEAR_RIP_S = 0.55` (the moment the front is open); `FLOOR_SPLIT_Y = -1.3` (below = cellar level);
`HIDE_KIND_DATA: Dictionary` keyed by kind with `enter_s, exit_s, eye_height, yaw_deg, pitch_min_deg,
pitch_max_deg, peek_yaw_deg, peek_pitch_max_deg, peek_open_s (0.3), peek_close_s (0.2)` from brief 7
(under_bed pitch: normal -10..+4, peek -10..+25; closet +/-15; locker +/-10).

`GameText` (`class_name GameText`): `NOTES`, `OBJECTIVES`, `THOUGHTS`, `DEATH_LINES`, `TUTORIALS`, `PROMPTS`,
`SCREEN` dictionaries (`StringName -> String`) with the final copy of brief 2.4, 2.5, 9.2, 9.4, and
`static func get_text(table: Dictionary, id: StringName) -> String`. Prompt ids: `open`, `close`, `take`,
`read`, `hide`, `smash`, `pry`, `unlock`, `drag_open`, `switch`, `look`, `carry_full`. Texts the brief does
not give (`close`, `drag_open`, `switch`, `look`, `carry_full`, and tutorials `tut_move`, `tut_look`,
`tut_flashlight`, `tut_hide`, `tut_peek`, `tut_battery_swap`, `tut_pistol`) are short placeholders marked
`# COPY: Game Director` in the file.

### 3.2 `Settings`

```gdscript
signal changed(key: StringName)
var look_sensitivity: float = 1.0   # 0.5 - 2.0
var brightness: float = 1.0         # 0.5 - 2.0 (level_art B2.2)
var master_volume: float = 1.0      # 0 - 1 linear; applied to AudioServer bus 0
var noise_ring: bool = true
var vibration: bool = true          # P2
func set_value(key: StringName, value: Variant) -> void   # clamps, applies, saves, emits changed
func get_value(key: StringName) -> Variant
func load_settings() -> void
func save_settings() -> void        # ConfigFile at user://settings.cfg
```

`brightness` multiplies exactly two things, each by the node that owns it, on `_ready` and on
`changed(&"brightness")`: the `WorldEnvironment` ambient energy (level: `LookSettings.ambient_energy *
brightness`) and the player-glow energy (player; the title camera's glow in the level). It never touches
the torch, bulbs, fog or the post shader.

### 3.3 `Controls`

```gdscript
signal action_pressed(action: StringName)
signal action_released(action: StringName, held_s: float)
signal action_cancelled(action: StringName)
var enabled: bool = true    # Game sets it: true only in state `playing`
var move: Vector2 = Vector2.ZERO   # x: +right, y: +forward. ZERO or unit length (speed is digital)
func set_move(stick: Vector2) -> void        # raw stick -1..1; applies the 15 % dead zone, normalises
func add_look(delta_px: Vector2) -> void     # drag delta in reference pixels (1920-wide canvas units)
func consume_look() -> Vector2               # returns the accumulated delta and clears it
func press(action: StringName) -> void
func release(action: StringName) -> void
func cancel(action: StringName) -> void      # ends a held action as "never mind": emits action_cancelled,
                                             # not action_released
func is_held(action: StringName) -> bool
func get_held_time(action: StringName) -> float
func release_all() -> void
```

While `enabled` is false: `move` is ZERO, look is discarded, presses are ignored except `pause`. `press`
on an already-held action is ignored; `release` / `cancel` of an action that is not held are ignored.
`process_mode = ALWAYS`. The keyboard fallback calls these same functions (it never cancels). The player
multiplies `consume_look()` by `0.18 * Settings.look_sensitivity` degrees per pixel.
`cancel` exists for brief 9.2: a touch that landed on INTERACT, turned into a look drag and lifted within
0.3 s must not act (5.2, 5.8). A listener that acts on release must do nothing on `action_cancelled`.

### 3.4 `Game` - state and win/lose flow

```gdscript
signal state_changed(state: StringName, previous: StringName)
signal title_requested()            # go_to_title(): Main must load the level in title mode
signal run_requested()              # start_run(): Main must (re)load the level
signal run_started()                # begin_play(): state is `playing`, clock at 0
signal flag_changed(flag: StringName, value: Variant)
signal menace_changed(level: int)
signal objective_changed(objective_id: StringName, text: String)
signal thought_shown(thought_id: StringName, text: String)
signal tutorial_requested(tutorial_id: StringName, text: String)
signal note_opened(note_id: StringName, text: String)
signal note_closed(note_id: StringName)
signal cue_fired(cue_id: StringName)
signal player_died(cause: StringName)
signal player_escaped(run_time_s: float)
signal player_registered(player: PlayerBase)
signal stalker_registered(stalker: StalkerBase)
signal stalker_state_changed(state: StringName, previous: StringName)   # mirror of the registered stalker

var state: StringName = Ids.STATE_TITLE
var menace: int = 0
var run_time_s: float = 0.0          # advances only in `playing`
var player: PlayerBase = null
var stalker: StalkerBase = null
var death_cause: StringName = &""
var current_objective: StringName = &""

func go_to_title() -> void
func start_run() -> void
func begin_play() -> void
func pause() -> void
func resume() -> void
func open_note(note_id: StringName) -> void
func close_note() -> void
func kill_player(cause: StringName) -> void
func escape() -> void
func is_playing() -> bool
func set_flag(flag: StringName, value: Variant = true) -> void
func get_flag(flag: StringName, default_value: Variant = false) -> Variant
func set_menace(level: int) -> void           # only ever raises
func show_objective(objective_id: StringName) -> void
func show_thought(thought_id: StringName) -> void
func request_tutorial(tutorial_id: StringName) -> void   # emits once per app launch per id
func cue(cue_id: StringName) -> void
func register_player(p: PlayerBase) -> void
func register_stalker(s: StalkerBase) -> void
func unregister_player(p: PlayerBase) -> void
func unregister_stalker(s: StalkerBase) -> void
```

State machine (`process_mode = ALWAYS`; `Controls.enabled = (state == playing)` on every change):

| Call | Allowed from | Effect |
|---|---|---|
| `go_to_title()` | any | unpause tree; state `title`; emit `title_requested` |
| `start_run()` | any | unpause; `Inventory.reset()`; flags cleared (`boards_left = 3`); menace 0; `run_time_s = 0`; `NoiseBus.clear()`; emit `run_requested`. State stays as it was until `begin_play()` |
| `begin_play()` | after the level is ready | state `playing`; emit `run_started`; `show_objective(obj_start)`; `request_tutorial(tut_move)`, `tut_look`; 4 s later `tut_flashlight` |
| `pause()` / `resume()` | `playing` / `paused` | tree paused / unpaused; state `paused` / `playing`. `Controls` action `pause` calls `pause()` |
| `open_note(id)` | `playing` | tree paused; state `reading`; `Inventory.add_item(id)`; emit `note_opened(id, text)` |
| `close_note()` | `reading` | unpause; state `playing`; emit `note_closed(id)`; `note_01` -> `request_tutorial(tut_crouch)`; `note_02` -> `show_objective(obj_chain)` |
| `kill_player(cause)` | `playing` | state `dead`; `death_cause = cause`; emit `player_died`. Tree stays unpaused (the death sequence animates) |
| `escape()` | `playing` | state `escaped`; emit `player_escaped(run_time_s)` |

Flag and menace rules inside `Game` (it listens to `Inventory.item_added`):
`pistol` -> `has_pistol`, `request_tutorial(tut_pistol)`; `key_front_door` -> `has_key_front_door`;
`crowbar` -> `has_crowbar`; first of `key_front_door` / `crowbar` -> `set_menace(2)`; after either, objective
`obj_need_crowbar` / `obj_need_key` / `obj_exit` per brief 2.5; `boards_left` dropping below 3 -> `set_menace(3)`.
Who sets the other flags: `bank_smashed` (piggy bank), `stalker_released` + `set_menace(1)` (stalker at
`s2_emerged`), `study_unlocked` (`door_study`), `boards_left` and `deadbolt_unlocked` (`door_front`),
`nest_return_done` (stalker). Who shows the other lines: `obj_front_door` and all `think_*` (the
interactable concerned), `obj_hide` (stalker, breakout t = 6.0), `obj_study` (stalker, `first_search_ended`),
`think_dark_zone` (flashlight); `tut_hold_breath` (stalker, with cue `s3_lesson_started`). Objective lines
stay 5 s (`obj_hide`: 3 s), thoughts 3.5 s (the UI times them).

Death and escape timelines are driven by each listener from `player_died` / `player_escaped` using the
`Balance` constants (sound.md 7.3 and 9.5 give the sound side):

| t after `player_died` | Who | What |
|---|---|---|
| 0 | stalker | shriek at its head; if the player was hidden the spot's tear-open sound has already played (5.7) |
| 0 - 0.3 | player | camera wrenched to its face; torch dies at 0.3 s |
| 0.55 | stalker | `sfx_death_crack` |
| 0.9 (`DEATH_CUT_S`) | all | UI: hard cut to black. Audio: every voice stopped, gate closed (4.6). Stalker: brain and audio off. Player: sound components off. Emitters: off (ground rule 8) |
| 2.9 | audio / UI | death drone fades in; death line |
| 4.4 | UI | buttons |

| t after `player_escaped` | Who | What |
|---|---|---|
| 0 | stalker, player, emitters | stop thinking and sounding at once (ground rule 8) |
| 0 - 0.5 (`ESCAPE_FADE_S`) | audio / UI | world voices and tension fade out, ducks released, rain opens up; fade to the escape screen |
| 4.0 (`ESCAPE_DOOR_CREAK_S`) | audio | `sfx_escape_creak` |
| 6.0 (`ESCAPE_BUTTONS_S`) | UI | buttons |

### 3.5 `Level` - world registry and room graph

```gdscript
signal level_ready()
signal level_cleared()
signal player_room_changed(room_id: StringName, previous: StringName)
signal door_state_changed(door: DoorBase, state: StringName)
signal light_state_changed(light: LightBase, state: StringName)
enum Acoustic { SAME_ROOM, OPEN_PATH, BLOCKED, OTHER_FLOOR }

var is_ready: bool = false
var player_room: StringName = &""      # room of the tracked node, sampled at 10 Hz, changes after 2 equal samples
var floor_split_y: float = Balance.FLOOR_SPLIT_Y

func register(node: Node) -> void      # RoomVolume, RoomOpening, Interactable (by instance_id), HazardZone
func unregister(node: Node) -> void
func register_point(point: Node3D) -> void     # by node name
func clear() -> void                   # emits level_cleared
func finish_setup() -> void            # called by the level root after the nav bake; emits level_ready
func set_tracked(node: Node3D) -> void # the player in play, the title camera on the title screen

func get_by_id(id: StringName) -> Node          # interactables, hazards and points share one id space
func get_interactables(type: StringName = &"") -> Array[Interactable]
func get_doors() -> Array[DoorBase]
func get_lights() -> Array[LightBase]
func get_hiding_spots(room_id: StringName = &"") -> Array[HidingSpotBase]
func get_hazards(zone_type: StringName = &"") -> Array[HazardZone]
func get_point(id: StringName) -> Node3D
func get_points(prefix: String) -> Array[Node3D]

func get_room(room_id: StringName) -> RoomVolume
func get_rooms() -> Array[RoomVolume]
func room_at(position: Vector3) -> StringName   # analytic box test, rooms tried in Ids.ROOMS order (first
                                                # match wins); in none: nearest room within 1.0 m; else &""
func floor_at(position: Vector3) -> int         # -1 if position.y < floor_split_y, else 0
func is_room_lit(room_id: StringName) -> bool   # any registered light of that room is `on`
func get_adjacent_rooms(room_id: StringName) -> Array[StringName]
func can_stalker_reach(from_room: StringName, to_room: StringName) -> bool
func get_acoustic(listener_position: Vector3, source_position: Vector3) -> Acoustic
func notify_door_state(door: DoorBase) -> void
func notify_light_state(light: LightBase) -> void
```

The room graph: nodes are room ids; edges come from every `DoorBase` (`room_a`, `room_b`) and every
`RoomOpening`. An edge with an empty room id (`door_front`: `room_b = &""`, the outside) is not part of the
graph. `player_room` keeps its last value while the tracked node is in no room. `can_stalker_reach` = breadth-first search over edges whose door is not `locked` (openings
always pass). `get_acoustic`: same room (or a room unknown) -> `SAME_ROOM`; otherwise let `n` be the
length of the shortest path using only openings and doors with `blocks_sound() == false`. Same floor
(`floor_at` equal): `n <= 3` -> `OPEN_PATH`, else `BLOCKED`. Different floors: `n <= 1` -> `OPEN_PATH`
(the open stairwell), else `OTHER_FLOOR` - so whatever walks the kitchen is heard through the cellar
ceiling even though the cellar door is broken. Base classes register themselves in `_ready` and
unregister in `_exit_tree`; lookups are valid once `level_ready` has fired.

### 3.6 `NoiseBus` and `NoiseEvent` - the noise event system

```gdscript
# scripts/core/noise_event.gd
class_name NoiseEvent extends RefCounted
var position: Vector3
var loudness: float          # 0 - 1
var source: Node             # who made it (may be null)
var tag: StringName          # sfx group or a label
var room_id: StringName      # Level.room_at(position) at emit time
var floor_level: int         # Level.floor_at(position)
var house_wide: bool         # loudness >= Balance.HOUSE_WIDE_LOUDNESS
var mask: float              # NoiseBus.mask at emit time (1.0 when house_wide)
var time_s: float            # Game.run_time_s

# autoload/noise_bus.gd
signal noise_emitted(event: NoiseEvent)
var mask: float = 1.0        # thunder mask
func emit_noise(position: Vector3, loudness: float, source: Node = null, tag: StringName = &"") -> NoiseEvent
func set_mask(multiplier: float, duration_s: float) -> void    # restores 1.0 after duration (pausable)
func hearing_radius(event: NoiseEvent, listener_position: Vector3, hearing_multiplier: float) -> float
func perceived(event: NoiseEvent, listener_position: Vector3, hearing_multiplier: float) -> float
func get_recent(max_age_s: float) -> Array[NoiseEvent]         # newest first, ring buffer of 32
func clear() -> void
```

- **Reporting.** Anything that makes a sound the stalker could hear calls `Sfx.play_noise(...)` (3.7), which
  calls `NoiseBus.emit_noise`. `emit_noise` clamps loudness to 0-1, returns `null` and emits nothing when
  loudness <= 0 or `Game.state != playing`. Sounds of the stalker and of the world have manifest loudness 0,
  and a player sound without a row in brief 6.3 has loudness 0, so every emitted event is a player-caused
  noise that the brief lists. `event.source` is the node that made it - for interactables the interactable
  itself - which is how the stalker tells a `door_front` noise from any other (5.7).
- **Receiving.** The stalker's `Senses` connects to `noise_emitted` and applies brief 6.2 with the two
  helper functions, which hold the formula once:
  `occlusion` = 1.0 if `event.room_id == Level.room_at(listener_position)` or either is empty; 0.5 if
  `event.floor_level != Level.floor_at(listener_position)`; else 0.8.
  `hearing_radius = 30 * loudness * occlusion * hearing_multiplier * event.mask`.
  `perceived = 1.0` if `event.house_wide`, else `1 - distance / hearing_radius` (<= 0 means not heard).
  (House-wide = exact position: TD reading of "it now knows exactly where"; Game Director may change it.)
- Other listeners: the HUD noise ring (every event), the dormant stalker (S1), tests.

### 3.7 `Sfx`, `SfxClip`, `SfxBackend` - the sound player

Split so that game logic never depends on audio playback: the `Sfx` autoload (foundation) owns the
manifest, group lookup, variation picking, fallbacks, final volume/pitch and noise emission, and works
with no backend at all (headless, or before `audio_runtime` lands). Actual playback is done by a backend
scene that `Sfx` loads at `_ready` if `res://scenes/audio/audio_runtime.tscn` exists and adds as its child.

```gdscript
# scripts/core/sfx_clip.gd
class_name SfxClip extends RefCounted
var id: StringName
var group: StringName
var category: StringName
var file: String
var loop: bool
var priority: StringName      # P0 / P1 / P2 (production priority, not used at runtime)
var spatial_3d: bool          # manifest "spatial" == "3d"
var bus: StringName
var volume_db: float
var pitch_random: float
var max_distance: float
var noise_loudness: float
var missing: bool             # true when `file` does not exist in the project (set when the manifest loads)
var stream: AudioStream       # filled by the backend on first use

# scripts/core/sfx_backend.gd
class_name SfxBackend extends Node
func start_voice(clip: SfxClip, position: Vector3, target: Node3D, volume_db: float, pitch: float,
		fade_in_s: float) -> int                      # returns a handle > 0, or -1
func stop_voice(handle: int, fade_out_s: float) -> void
func set_voice_volume(handle: int, volume_db: float, fade_s: float) -> void
func set_voice_pitch(handle: int, pitch: float) -> void
func is_voice_playing(handle: int) -> bool
func stop_all_voices(fade_out_s: float) -> void
func preload_clips(clips: Array[SfxClip]) -> void    # coroutine; loads a few streams per frame
func get_fallback_groups() -> Dictionary             # group -> { "group": StringName, "volume_db": float,
                                                     # "pitch": float }; base class returns {}

# autoload/sfx.gd
signal manifest_loaded(clip_count: int)
signal preload_finished()
signal sound_played(group: StringName, clip: SfxClip, position: Vector3, loudness: float)
const MANIFEST_PATH: String = "res://assets/audio/sfx_manifest.json"
const BACKEND_SCENE: String = "res://scenes/audio/audio_runtime.tscn"
const NO_POSITION: Vector3 = Vector3.INF

func has_group(group: StringName) -> bool
func get_groups() -> Array[StringName]
func get_clips(group: StringName) -> Array[SfxClip]
func get_noise_loudness(group: StringName) -> float        # manifest value of the group (0 if unknown)
func is_playable(group: StringName) -> bool                 # has a clip that is not missing, or a fallback that has
func register_clip(clip: SfxClip) -> void                  # tests add clips without touching the manifest
func has_backend() -> bool
func get_backend() -> SfxBackend
func preload_all() -> void                                  # coroutine; emits preload_finished

func play(group: StringName, position: Vector3 = NO_POSITION, volume_db: float = 0.0,
		pitch: float = 1.0) -> int
func play_on(group: StringName, target: Node3D, volume_db: float = 0.0, pitch: float = 1.0) -> int
func play_noise(group: StringName, position: Vector3, source: Node = null, loudness: float = -1.0,
		volume_db: float = 0.0, pitch: float = 1.0) -> int
func play_loop(group: StringName, position: Vector3 = NO_POSITION, fade_in_s: float = 0.0,
		volume_db: float = 0.0) -> int
func play_loop_on(group: StringName, target: Node3D, fade_in_s: float = 0.0,
		volume_db: float = 0.0) -> int
func stop(handle: int, fade_out_s: float = 0.0) -> void
func set_volume(handle: int, volume_db: float, fade_s: float = 0.0) -> void
func set_pitch(handle: int, pitch: float) -> void
func is_playing(handle: int) -> bool
func stop_all(fade_out_s: float = 0.0) -> void
```

Behaviour (binding):

- `_ready`: parse the manifest (the fixed contract: `{"version": 1, "clips": [...]}`) into `SfxClip`s
  grouped by `group` (the fields `prompt`, `duration_seconds`, `prompt_influence` and `trigger` are for the
  generation pipeline and are not kept); set `clip.missing = not ResourceLoader.exists(clip.file)`; a
  missing or broken manifest is a `push_error` and an empty table, never a crash. Emit `manifest_loaded`.
  Then load the backend scene if it exists and read its `get_fallback_groups()`.
- **Which clip plays.** (1) The group's clips that are not `missing` form its bag. (2) If that bag is
  empty (every file was cut or failed generation) or the group is not in the manifest at all, and the
  fallback table has a row for the group, the clip comes from the fallback group's bag, with the row's
  `volume_db` added and its `pitch` multiplied in. One level only: a fallback's fallback is not followed.
  (3) Otherwise nothing plays and the call returns -1. A missing clip is never picked, so a cut variation
  is never a silent step.
- **Non-repeating variation**: per group a shuffled bag of clip indices; a clip is not reused until the
  bag is empty, and the first clip of a new bag is never the last clip of the old one (groups of 1 excepted).
- Final volume = `clip.volume_db + volume_db`; final pitch = `pitch * (1 + randf_range(-pr, pr))` with
  `pr = clip.pitch_random` (loops: no random pitch).
- `play`: 3D clip + finite position -> positional; 2D clip -> non-positional, position ignored; 3D clip with
  `NO_POSITION` -> non-positional with one warning. `play_on` / `play_loop_on`: the voice follows `target` every
  frame and stops (0.1 s fade) if the target is freed.
- `play_noise`: plays exactly like `play`, then emits a noise event at `position` with
  `loudness < 0 ? get_noise_loudness(group) : loudness` and `tag = group` - always the group that was
  asked for, never the fallback's, and also when nothing could be played (cases 2 and 3, no backend).
- **Which call, which loudness.** sound.md marks every sound EVENT, LAYER or WORLD. EVENT -> `play_noise`.
  LAYER and WORLD -> `play` / `play_on`, never a noise event, whatever the group's manifest loudness is.
  An EVENT whose loudness in sound.md differs from its group's manifest value - a per-gait value, or a
  group shared by several events - is passed explicitly by the caller as an exported number: footsteps
  (`get_noise_loudness(group) * factor`; a landing uses the sprint factor), creaks (the triple by gait),
  `cloth_rustle` (stance change 0.02, under-bed peek 0.04), the turn scuff (0.02, also when it is played
  with `footstep_debris`), `door_locked_rattle` on `door_front` and `back_door_utility` (0.30).
- `play_loop` / `play_loop_on`: for clips with `loop == true`; return a handle used with `stop`, `set_volume`,
  `set_pitch`. Handles are unique increasing ints; `-1` means nothing is playing.
- **Missing things never break gameplay**: a group known to neither the manifest nor the fallback table ->
  `push_warning` once per group, return -1, no noise unless `loudness >= 0` was passed. No backend -> the
  noise event and `sound_played` are still emitted, return -1, and `preload_all` finishes at once.
- `sound_played` fires for every `play*` call on a group known to the manifest or the fallback table,
  with the clip that plays (`null` if none could). Tests, the HUD's heartbeat pulse and the ducks listen to it.
- `process_mode = ALWAYS` (the backend decides which voices pause, 4.3).
- The manifest is a plain JSON file: an exported build needs `*.json` in the export preset's
  non-resource include filter (note it in README.md; running inside Xogot needs nothing).

### 3.8 `Inventory`

```gdscript
signal item_added(item_id: StringName, amount: int)
signal item_removed(item_id: StringName, amount: int)
signal changed()
func add_item(item_id: StringName, amount: int = 1) -> int      # returns the amount actually added
func remove_item(item_id: StringName, amount: int = 1) -> bool
func has_item(item_id: StringName) -> bool
func count(item_id: StringName) -> int
func can_add(item_id: StringName, amount: int = 1) -> bool
func reset() -> void     # empties, then adds `flashlight`
```

Counted items: `battery` (spares, cap 3), `ammo` (reserve rounds, no cap). Unique items (count 0/1):
`flashlight`, `pistol`, `key_study`, `key_front_door`, `crowbar`, `note_01`..`note_05`. Rounds in the
magazine belong to the pistol; flashlight charge belongs to the flashlight. A battery pickup when 3 are
carried: `add_item` returns 0, the pickup stays, its prompt is `carry_full`.

### 3.9 Contract base classes

```gdscript
# ---- scripts/core/interactable.gd
class_name Interactable extends Node3D
signal interacted(actor: PlayerBase, mode: StringName)
signal hold_progressed(ratio: float)
signal availability_changed()
enum Kind { TAP, QUICK_SLOW, HOLD }
@export var instance_id: StringName = &""
@export var interactable_type: StringName = &""     # one of Ids.TYPES
@export var room_id: StringName = &""              # set by the level
@export var enabled: bool = true
@export var keep_hold_progress: bool = false       # true only while a front-door board is the current step
func get_kind(actor: PlayerBase) -> Kind            # default TAP
func get_prompt(actor: PlayerBase) -> String        # "" = no prompt
func can_interact(actor: PlayerBase) -> bool        # default: enabled
func interact(actor: PlayerBase, mode: StringName) -> void   # TAP (mode quick) and QUICK_SLOW
func get_hold_duration(actor: PlayerBase) -> float  # HOLD: seconds for the current step
func get_hold_progress() -> float                   # 0 - 1
func hold_begin(actor: PlayerBase) -> void
func hold_tick(actor: PlayerBase, delta: float) -> void   # base: advances progress, emits hold_progressed,
                                                          # calls hold_finished at 1.0
func hold_end(actor: PlayerBase) -> void            # released early; resets progress unless keep_hold_progress
func hold_finished(actor: PlayerBase) -> void       # override: the action happens
func get_focus_position() -> Vector3                # child Marker3D "Focus" if present, else global_position
static func find_for(node: Node) -> Interactable    # node or nearest ancestor that is an Interactable

# ---- scripts/core/door_base.gd
class_name DoorBase extends Interactable
signal state_changed(state: StringName, previous: StringName)
@export var room_a: StringName = &""                # the +Z side of the door scene
@export var room_b: StringName = &""                # the -Z side; &"" = outside the house (door_front)
@export_enum("closed", "open", "locked", "broken") var initial_state: String = "closed"   # the start state
@export var required_key: StringName = &""
func get_state() -> StringName
func set_state(new_state: StringName) -> void       # stores, emits, calls Level.notify_door_state(self)
func is_passable() -> bool                          # open or broken
func blocks_sound() -> bool                         # closed or locked
func can_be_forced() -> bool                        # base: state == closed
func force_open(by: Node3D) -> void                 # the stalker's shove lands; base: set_state(open) at once
func break_open() -> void                           # base: set_state(broken)
func get_doorway_position() -> Vector3              # global origin of the door scene
func get_doorway_normal() -> Vector3                # unit, horizontal, from the room_a side to the room_b side
func get_other_room(room: StringName) -> StringName

# ---- scripts/core/light_base.gd      (one entity per brief id light_<room>: the switch owns the state)
class_name LightBase extends Interactable
signal state_changed(state: StringName, previous: StringName)
@export_enum("off", "on") var initial_state: String = "off"
func get_state() -> StringName                      # off / on / burst
func is_on() -> bool
func switch_to(on: bool, by: Node3D = null) -> void # no effect once burst; calls Level.notify_light_state
func start_dying(delay_s: float = 1.5) -> void      # flicker, then burst(); ignored if not on or already dying
func is_dying() -> bool
func burst() -> void
func dip(ratio: float, duration_s: float) -> void   # cosmetic: output x ratio for duration_s (S1: 0.8, 0.15)
func get_brightness() -> float                      # 0 when off / burst, 1 when on and steady; follows
                                                    # flicker, flutter and dips (light strip, tests)
func get_bulb_position() -> Vector3

# ---- scripts/core/hiding_spot_base.gd
class_name HidingSpotBase extends Interactable
signal occupant_changed(occupant: PlayerBase)
signal tear_started()                               # tear_open() was called: the occupant can no longer leave
signal torn_open()                                  # the front is open (Balance.TEAR_RIP_S later)
@export_enum("closet", "locker", "under_bed") var kind: String = "closet"
func get_view_transform() -> Transform3D            # global eye pose inside; -Z looks out (child "ViewAnchor")
func get_peek_transform() -> Transform3D            # global eye pose at full peek (child "PeekAnchor")
func get_exit_position() -> Vector3                 # the stand point: global floor point in front of the spot
                                                    # where the player stood to get in and steps out to
func get_inspect_position() -> Vector3              # global floor point where the stalker stands to inspect
func get_occupant() -> PlayerBase
func is_occupied() -> bool
func begin_enter(player: PlayerBase) -> void        # spot plays its enter animation + sound/noise
func finish_enter(player: PlayerBase) -> void       # sets the occupant
func begin_exit(player: PlayerBase) -> void
func finish_exit(player: PlayerBase) -> void        # clears the occupant
func begin_peek() -> void
func end_peek() -> void
func set_peek_amount(ratio: float) -> void          # 0 - 1; stored
func get_peek_amount() -> float                     # the HUD overlay reads it
func tear_open() -> void                            # the stalker found the occupant: tear_started now,
                                                    # torn_open after Balance.TEAR_RIP_S

# ---- scripts/core/hazard_zone.gd
class_name HazardZone extends Area3D
signal active_changed(active: bool)
@export var instance_id: StringName = &""
@export_enum("creaky_board", "creaky_tread", "debris_patch", "dark_zone") var zone_type: String = "creaky_board"
@export var active: bool = true
@export var activate_on_cue: StringName = &""       # e.g. s2_burst for the kitchen debris
@export var visual_path: NodePath                   # node shown only while active
func set_active(value: bool) -> void
func contains_point(point: Vector3) -> bool
# dark_zone only: body_entered / body_exited of a PlayerBase call player.set_in_dark_zone(true / false)

# ---- scripts/core/room_volume.gd      (children: one or more CollisionShape3D with BoxShape3D)
class_name RoomVolume extends Area3D
@export var room_id: StringName = &""
@export var floor_y: float = 0.0
@export var ambience_layers: Dictionary = {}        # loop group (String) -> volume_db (float); from sound.md 9.1
func contains_point(point: Vector3) -> bool
func distance_to_point(point: Vector3) -> float
func get_area_m2() -> float
func get_random_point() -> Vector3                  # on the floor, inside a box
func get_boxes() -> Array[AABB]                     # global boxes (level test: no two rooms overlap)
# reverb uses the built-in Area3D properties reverb_bus_enabled / _name / _amount / _uniformity (4.4)

# ---- scripts/core/room_opening.gd
class_name RoomOpening extends Node3D
@export var room_a: StringName = &""
@export var room_b: StringName = &""

# ---- scripts/core/floor_surface.gd
class_name FloorSurface extends StaticBody3D
@export_enum("wood", "carpet", "tile", "concrete", "stairs", "debris") var surface_id: String = "wood"

# ---- scripts/core/surface_probe.gd
class_name SurfaceProbe extends RefCounted
class Hit extends RefCounted:
	var on_floor: bool
	var surface_id: StringName      # debris if inside an active debris_patch; default wood
	var hazard_type: StringName     # &"", creaky_board or creaky_tread
	var hazard: HazardZone
	var floor_y: float
static func probe(space: PhysicsDirectSpaceState3D, foot_position: Vector3) -> Hit
# ray from foot + 0.5 m up to 1.0 m below, mask world -> nearest FloorSurface ancestor of the collider;
# point query at foot + 0.1 m up, mask hazards, areas only -> active HazardZones. Physics frame only.
static func creaky_at(space: PhysicsDirectSpaceState3D, foot_position: Vector3) -> HazardZone
# the point query alone: the active creaky_board / creaky_tread the feet are in, or null. Cheap enough to
# call every physics frame while a walker moves (5.1 footsteps, 5.7 audio).

# ---- scripts/core/sfx_emitter_3d.gd      (level-placed sound source; 4.11)
class_name SfxEmitter3D extends Node3D
@export var sfx_group: StringName = &""
@export_enum("loop", "interval") var mode: String = "loop"
@export var interval_min_s: float = 2.0
@export var interval_max_s: float = 5.0
@export var volume_db: float = 0.0
@export var autostart: bool = true
@export var stop_on_cue: StringName = &""
@export var resume_on_cue: StringName = &""
@export var end_on_cue: StringName = &""            # optional: stop for good on this cue (0.5 s fade)
@export var stop_fade_s: float = 0.3
@export var resume_fade_s: float = 4.0
func start(fade_in_s: float = 0.5) -> void
func stop(fade_out_s: float = 0.5) -> void
func is_running() -> bool

# ---- scripts/core/fx_burst.gd            (one-shot effect; scenes are owned by `look`, 5.9)
class_name FxBurst extends CPUParticles3D
func play() -> void                                 # restart(); the scene sets one_shot, amount, lifetime, look
func play_at(global_point: Vector3) -> void         # moves there first

# ---- scripts/core/player_base.gd
class_name PlayerBase extends CharacterBody3D
signal movement_state_changed(state: StringName, previous: StringName)
signal flag_changed(flag: StringName, value: bool)
signal stepped(surface_id: StringName, hazard_type: StringName, loudness: float)
signal interaction_target_changed(target: Interactable)
signal hold_progress_changed(ratio: float)
signal hiding_entered(spot: HidingSpotBase)         # entry finished
signal hiding_exited(spot: HidingSpotBase)          # exit finished
signal gasped(spot: HidingSpotBase)
signal battery_changed(charge_ratio: float, spares: int)
signal stamina_changed(ratio: float)
signal breath_changed(ratio: float)
signal ammo_changed(magazine: int, reserve: int)
signal dark_zone_changed(inside: bool)
var eye_height: float = 1.6
func get_movement_state() -> StringName
func set_movement_state(new_state: StringName) -> void
func get_flag(flag: StringName) -> bool             # Ids.PFLAG_*; flashlight_on = light is actually shining
func set_flag(flag: StringName, value: bool) -> void
func get_eye_position() -> Vector3
func get_feet_position() -> Vector3
func get_look_direction() -> Vector3
func get_camera() -> Camera3D
func is_crouched() -> bool
func is_hiding() -> bool
func get_hiding_spot() -> HidingSpotBase
func enter_hiding(spot: HidingSpotBase) -> void
func exit_hiding() -> void
func is_in_dark_zone() -> bool
func set_in_dark_zone(inside: bool) -> void
func get_stamina_ratio() -> float
func get_battery_ratio() -> float
func get_breath_ratio() -> float
func get_magazine() -> int
func set_magazine(rounds: int) -> void              # the pistol reports here; emits ammo_changed
func add_recoil(pitch_degrees: float, recover_s: float) -> void
func add_shake(roll_degrees: float, duration_s: float) -> void   # one short camera roll kick (level_art B4)
func get_interaction_target() -> Interactable
func warp_to(position: Vector3, yaw_degrees: float) -> void

# ---- scripts/core/stalker_base.gd
class_name StalkerBase extends CharacterBody3D
signal state_changed(state: StringName, previous: StringName)
signal sub_step_changed(sub_step: StringName)       # &"", listen, inspect
signal heard_noise(event: NoiseEvent, perceived: float)
signal noticed_player(cause: StringName)
signal was_hit(hit_number: int)
@export var horseshoe_points: Array[StringName] = []   # menace-3 patrol: ordered point ids, walked end to
                                                       # end and back (brief 6.5). Set by the level from level_art A6.2
@export var s6_waypoints: Array[StringName] = [
	&"stair_top_point", &"stair_foot_point", &"nest_route_a", &"nest_point"]   # S6 way in; reversed = way out
func get_state() -> StringName
func set_state(new_state: StringName) -> void
func get_sub_step() -> StringName
func get_head_position() -> Vector3
func get_facing() -> Vector3
func get_aim_points() -> PackedVector3Array        # global points on its body (feet + 0.5, 1.0, 1.5, 1.9 m)
func apply_hit(from_position: Vector3) -> bool      # true if the hit had an effect (brief 6.6)
func is_deaf() -> bool
func is_harmless() -> bool
func get_inspected_spot() -> HidingSpotBase         # spot it is inspecting, or null
func force_state(new_state: StringName, data: Dictionary = {}) -> void   # tests / debug start; data keys:
                                                    # target (Vector3), spot (HidingSpotBase), duration (float)
```

`PlayerBase._ready` and `StalkerBase._ready` call `Game.register_*`; `_exit_tree` unregisters.

Default behaviour the base classes must ship with (this is what other packages' tests stand on):

| Class | Working default |
|---|---|
| `Interactable` | registers with `Level`; `interact` emits `interacted`; full hold bookkeeping (`hold_tick` advances by `delta / get_hold_duration`, emits, calls `hold_finished`); `find_for` |
| `DoorBase` | state = `initial_state` in `_ready`; `set_state`, `force_open`, `break_open` change state at once and notify `Level`; doorway position / normal from its own transform |
| `LightBase` | state from `initial_state`; `switch_to` and `burst` change state at once and notify `Level`; `start_dying` waits `delay_s` (pausable) then `burst()`; `get_brightness` 1.0 when on (x the dip ratio during a dip), else 0; bulb position = own position |
| `HidingSpotBase` | anchors from the named child markers, else from its own transform (view 0.5 m behind the origin at the kind's eye height, exit and inspect 0.5 m in front); `finish_enter` / `finish_exit` set and clear the occupant and emit; `tear_open` emits `tear_started`, then `torn_open` after `TEAR_RIP_S` (pausable); peek amount stored |
| `HazardZone` | registers; cue activation; `dark_zone` body callbacks; `visual_path` node follows `active` |
| `SfxEmitter3D` | complete, 4.11 |
| `FxBurst` | complete: `_ready` sets `cast_shadow` off, `layers` = render layer 1 and, when the scene's `one_shot` is true, `emitting = false` (the two continuous effects, rain and beam dust, keep `one_shot` false and are switched with `emitting` by their owner); `play` restarts the burst |
| `PlayerBase` | flag dictionary with `flag_changed`; movement state with signal; `enter_hiding` is instant (`begin_enter`, `finish_enter`, state `hiding`, `hiding_entered`), `exit_hiding` the reverse; eye position = origin + up x `eye_height`; `get_camera` = first `Camera3D` descendant; look direction = camera -Z (own -Z without a camera); ratios return 1.0; `set_magazine`, `set_in_dark_zone` store and emit; `add_recoil` and `add_shake` do nothing |
| `StalkerBase` | state `dormant`; `set_state` / `force_state` store and emit; `apply_hit` counts, emits `was_hit` and returns true unless the state is `dormant`, `breakout`, `stagger` or `retreat`; head = origin + 1.85 m; `is_deaf` / `is_harmless` derived from the state |

### 3.10 `Main` (`scenes/main.tscn`, `scripts/core/main.gd`)

```
Main (Node)  main.gd                          process_mode ALWAYS
├─ WorldView (SubViewportContainer)           stretch = false; anchored top-left; texture_filter = Nearest;
│   │                                         mouse_filter = Ignore; group "world_view"; size and scale set by main.gd
│   └─ WorldViewport (SubViewport)            size set by main.gd; render_target_update_mode = Always;
│                                             audio_listener_enable_3d = true; own_world_3d = false;
│                                             positional_shadow_atlas_size = 1024;
│                                             positional_shadow_atlas_quad_0 = 1 (SHADOW_ATLAS_QUADRANT_SUBDIV_1);
│                                             msaa_3d / screen_space_aa / use_taa off; scaling_3d_scale = 1.0;
│                                             gui_disable_input = true; process_mode PAUSABLE
│                                             (the level instance is its only child)
├─ HudLayer (CanvasLayer, layer 10)           receives scenes/ui/hud.tscn
└─ ScreenLayer (CanvasLayer, layer 20)        receives scenes/ui/screens.tscn
```

```gdscript
class_name Main extends Node
const LEVEL_SCENE: String = "res://scenes/level/house.tscn"
const HUD_SCENE: String = "res://scenes/ui/hud.tscn"
const SCREENS_SCENE: String = "res://scenes/ui/screens.tscn"
const POST_MATERIAL: String = "res://assets/materials/post_retro.tres"
func get_world_viewport() -> SubViewport
func get_level() -> Node
func get_pixel_scale() -> int        # device pixels per world pixel (n below)
func apply_look() -> void            # re-reads LookSettings: sizes the view, sets shader globals and post uniforms
```

**World view size - whole device pixels.** The world is drawn at about `LookSettings.target_rows` (360)
rows and scaled up by a whole number of device pixels, so every world pixel is the same hard square on
every screen (a `stretch_shrink` in canvas units would give uneven pixels on any phone whose width is not
1920). In `apply_look()`, and again on `get_window().size_changed`:

```
window_px    = get_window().size                               # device pixels
n            = max(1, roundi(float(window_px.y) / look.target_rows))
WorldViewport.size = Vector2i(ceili(window_px.x / float(n)), ceili(window_px.y / float(n)))
canvas_scale = float(window_px.x) / get_viewport().get_visible_rect().size.x   # device px per canvas unit
WorldView.position = Vector2.ZERO
WorldView.size  = Vector2(WorldViewport.size)
WorldView.scale = Vector2.ONE * (n / canvas_scale)
```

Examples: 1920 x 1080 -> n 3 -> 640 x 360. iPhone 2532 x 1170 -> n 3 -> 844 x 390. iPad 2360 x 1640 ->
n 5 -> 472 x 328. The view overhangs the right / bottom edge by less than n device pixels; that is fine.
`apply_look()` also calls `RenderingServer.global_shader_parameter_set` for `psx_snap_rows` and
`psx_affine_amount`, and - if `POST_MATERIAL` exists - gives `WorldView` that material once and sets its
uniforms `color_levels` and `dither_strength` (1.0, or 0.0 when `look.dither_enabled` is false). Nothing
else drives the post material: fades and cuts to black are the UI's black cover, the vignette is a HUD
texture (5.8).

`own_world_3d` must stay false: pooled audio players live under the `Sfx` autoload and must share the
level's `World3D`. Flow: `_ready` -> `apply_look()` -> instance HUD / screens if they are not already
children and the files exist -> `await Sfx.preload_all()` -> `Game.go_to_title()`. On `title_requested` and
on `run_requested`: wait one frame (the UI has drawn black), free the old level, `Level.clear()` (the audio
backend stops all world voices on `Level.level_cleared`), instance `LEVEL_SCENE` into `WorldViewport`, await
`Level.level_ready`; for a run call `Game.begin_play()`. If `LEVEL_SCENE` does not exist yet, log one
warning and call `begin_play()` anyway.

### 3.11 `TestCase` (`scripts/test/test_case.gd`)

```gdscript
class_name TestCase extends Node
@export var test_name: String = ""
@export var timeout_s: float = 30.0                  # game seconds = physics frames / 60, not wall-clock
@export var sandbox_hud: bool = true                 # not headless: add the touch HUD so the phone can drive it
func run() -> void                                   # override; a coroutine; call the checks
func check(condition: bool, label: String) -> void
func check_eq(actual: Variant, expected: Variant, label: String) -> void
func check_near(actual: float, expected: float, tolerance: float, label: String) -> void
func wait_s(seconds: float) -> void                  # coroutine; counts physics frames
func wait_frames(count: int) -> void                 # coroutine
func begin_test_run() -> void                        # Game.start_run() + Game.begin_play()
func is_headless() -> bool                           # DisplayServer.get_name() == "headless"
```

In `_ready`, headless: set `get_window().size = Vector2i(1920, 1080)` (the headless window is otherwise
tiny, and every canvas-space touch position in a test assumes the reference canvas); `await run()`; print
`TEST PASS: <test_name>` or one `TEST FAIL: <label>` line per failed check; `queue_free` every child of
the test scene and wait two frames (so no node, voice or resource is alive at exit and Godot prints no
leak errors); `get_tree().quit(0 or 1)`. A watchdog counts physics frames and fails the test after
`timeout_s * 60` of them. Not headless (opened in Xogot or on desktop): `run()` is not called and nothing
quits - the scene is an interactive sandbox: `begin_test_run()` is called and, if `sandbox_hud` is true
and `Main.HUD_SCENE` exists, the HUD with its touch controls is added on a `CanvasLayer`, so the owner can
walk the player sandbox, open the test doors or shoot the test stalker with their thumbs.

Standard commands (P = `projects/not-a-sound`):

```
godot --headless --path P --import
godot --headless --fixed-fps 60 --path P res://scenes/test/test_<package_id>.tscn   # exit 0 and "TEST PASS"
gdformat --check P && gdlint P
```

`--fixed-fps 60` makes one rendered frame exactly one physics tick of 1/60 s, so a test takes the same
number of frames on a fast and a slow machine and `wait_s` is exact. A run also fails if its output
contains `SCRIPT ERROR`, `SHADER ERROR`, `Parse Error` or `ERROR:` - so expected failure paths use
`push_warning`, and `push_error` is kept for real faults. Noise events exist only in state `playing`: a
test calls `begin_test_run()` before it checks any noise.

### 3.12 `LookSettings` (`scripts/core/look_settings.gd`, instance `res://assets/look/look.tres`)

The one easy-to-find place where the owner tunes the look on the phone (level_art B2.2 asks for it):
open `look.tres` in Xogot's inspector, change a number, run. Defaults are level_art's values.

```gdscript
class_name LookSettings extends Resource
const PATH: String = "res://assets/look/look.tres"
@export_range(240, 540) var target_rows: int = 360          # internal resolution (270 / 216 are the slow-phone fallbacks)
@export_range(120.0, 360.0) var snap_rows: float = 180.0    # vertex snap grid, rows; cells are square
@export_range(0.0, 0.25) var affine_amount: float = 0.0
@export var color_levels: int = 32                          # 5 bits per channel
@export var dither_enabled: bool = true
@export var background_color: Color = Color("050608")
@export var fog_density: float = 0.045                       # exponential fog (the look)
@export var fog_use_depth: bool = false                      # level_art B2.2 fallback: depth fog 0 m .. fog_depth_end_m, curve 1.0
@export var fog_depth_end_m: float = 30.0
@export var ambient_color: Color = Color("1a2230")
@export var ambient_energy: float = 0.10
@export var glow_color: Color = Color("5a6a82")
@export var glow_energy: float = 0.12
@export var glow_range: float = 3.2
@export var flashlight_color: Color = Color("fff1d0")
@export var flashlight_energy: float = 3.0
@export var camera_fov: float = 68.0
@export var camera_far: float = 30.0
static func get_default() -> LookSettings    # loads PATH once and caches it; a fresh instance if the file is missing
```

Who reads it, once, in `_ready` (changing a value needs a restart of the run, not of the app):
`Main` (rows, snap, affine, colour depth, dither), `HouseLevel` (background, fog, ambient, title glow),
the player (glow, flashlight colour and energy, camera FOV and far). The viewmodels' own 360-row snap is
not here: it is the `snap_rows` value stored in the two `view` materials (section 8).

---

## 4. Audio architecture

### 4.1 Who owns what

`sound.md` + manifest: bus names and layout, effect values, reverb presets and which room uses which,
occlusion filter values, fade times, every group name, per-room ambience layers, every level, pitch,
interval and duck. This file: the mechanisms, and the name of the export each sound.md value goes into.
The exports sit on the root of `scenes/audio/audio_runtime.tscn` and on the Director's child nodes
(4.8-4.10). The defaults printed here are copies of sound.md v1.1; sound.md wins where they differ.
Plan lock: every ask of sound.md Appendix B2 (items 1-14) is accepted. Items 1-7 and 12-14 are written
into this file (4.1, 4.3, 4.5, 4.8, 4.11, 5.1, 5.6, 5.7, 5.8); items 8-11 (door and drawer end stops, bulb
ticks, the flashlight's refusal tap, 20 % stutter and conditional last click, the breath retrigger rules
and pitches, the stalker's palm, nest, slap and cower sounds) add no interface: the package that owns
the component implements them from sound.md's cue sheets, with the hook names of sound.md Appendix A.

| Export on `AudioRuntime` | Default (sound.md) | Role |
|---|---|---|
| `world_bus: StringName` | `World` | Parent bus of all diegetic sound. Its first `AudioEffectLowPassFilter` is the hiding muffle |
| `ambience_bus: StringName` | `Ambience` | Beds, thunder; the bus most ducks act on |
| `tension_bus: StringName` | `Tension` | The tension drones and stingers (faded on escape) |
| `rain_bus: StringName` | `Rain` | The bus whose low-pass and volume follow `rain_states` (4.6) |
| `unpaused_buses: Array[StringName]` | `[UI]` | Buses whose voices keep playing while the tree is paused |
| `end_state_buses: Array[StringName]` | `[Tension, UI, Ambience, Rain]` | The only buses a clip may start on after death's cut and after the escape (4.6) |
| `wall_bus`, `floor_bus: StringName` | empty | Optional dedicated occlusion buses (4.5). Empty = twin buses are created at runtime (sound.md requires twin mode) |
| `wall_cutoff_hz`, `wall_gain_db`, `wall_filter_db`, `wall_resonance` | 1100, -6, `FILTER_12DB`, 0.5 | Occlusion: behind a wall or closed door |
| `floor_cutoff_hz`, `floor_gain_db`, `floor_filter_db`, `floor_resonance` | 420, -2, `FILTER_24DB`, 0.6 | Occlusion: the other level |
| `open_path_gain_db: float` | -2.5 | Occlusion: through open doors |
| `hidden_cutoff_hz: Dictionary` | `{closet: 1400, locker: 1100, under_bed: 2200}` | Hiding muffle by spot kind |
| `hidden_cutoff_default_hz`, `peek_cutoff_hz`, `muffle_fade_s: float` | 1400, 5200, 0.35 | Hiding muffle: unknown kind, peeking, glide time |
| `ambience_fade_s: float` | 1.5 | Room-layer crossfade |
| `ducks: Array[Dictionary]` | rows D1-D6 of sound.md 12.2 (4.6) | Every bus duck, as data |
| `rain_states: Array[Dictionary]` | the rows of sound.md 9.5 (4.6) | Rain filter / gain moves, as data |
| `fallback_groups: Dictionary` | the fallbacks of sound.md 13 (below) | Returned by `get_fallback_groups()` to `Sfx` (3.7) |
| `near_boost_db: Dictionary` | `{Footsteps: 0, Objects: 0, Gun: 0, StalkerFeet: 6, StalkerVoice: 6, StalkerClose: 3, Emitters: 3}` (sound.md section 1) | Per-bus near-field boost used for each 3D voice's `max_db` (4.3); a bus's twins use its value; a bus not listed = 0 |
| `near_ceiling_db: float` | 6.0 | No voice is boosted past this level (4.3) |

`fallback_groups` default (group that may be cut -> what plays instead; one level deep):
`pickup_ammo` and `pickup_pistol` -> `pickup_battery`; `casing_soft` -> `casing_hard` at -6 dB;
`stalker_attack` and `stalker_retreat` -> `stalker_shriek`; `ui_note_close` -> `note_pickup`;
`wood_splinter` -> `door_shove` at -3 dB; `board_drop` -> `drawer_shut` at pitch 0.7. Any other cut group
plays nothing; its noise event (if it is an EVENT) is still emitted. (`ui_confirm` is not a group: the
confirm hook plays `ui_tap`, 5.8.)

`default_bus_layout.tres` is produced by `scenes/tools/build_bus_layout.tscn`: it builds the layout in
`AudioServer` from a table transcribed from sound.md section 1 (17 buses, in that order, with their sends,
volumes and effects; `add_bus`, `set_bus_name`, `set_bus_send`, `set_bus_volume_db`, `add_bus_effect`),
then saves `AudioServer.generate_bus_layout()` with `ResourceSaver`.

### 4.2 The path of one sound

`Sfx.play_noise(group, pos, source)` -> `Sfx` picks the variation (or the fallback), computes volume and
pitch, emits `sound_played` -> `backend.start_voice(clip, ...)` passes the end-state gate, takes a pooled
player, sets stream / bus / volume / pitch / max distance, classifies occlusion, plays -> `Sfx` emits the
noise event -> stalker `Senses` and the HUD noise ring receive it in the same frame.

### 4.3 Voices and pools (`audio_runtime.tscn`, real nodes)

```
AudioRuntime (Node) audio_runtime.gd [SfxBackend]     process_mode ALWAYS
├─ Shots3D (Node, PAUSABLE)      16 x AudioStreamPlayer3D   one-shots, positional
├─ Shots2D (Node, PAUSABLE)      12 x AudioStreamPlayer     one-shots, non-positional (breaths, heartbeat,
│                                                           torch, gun layers, thunder all meet here)
├─ Loops3D (Node, PAUSABLE)      10 x AudioStreamPlayer3D   loops (emitters, the stalker's two breaths)
├─ Loops2D (Node, ALWAYS)        12 x AudioStreamPlayer     loops (room beds, tension drones, death drone)
├─ Unpaused (Node, ALWAYS)        4 x AudioStreamPlayer     one-shots on `unpaused_buses`
└─ Director (Node, ALWAYS) audio_director.gd
    ├─ Mixer (Node) bus_mixer.gd
    ├─ Ambience (Node) ambience_layers.gd
    ├─ Tension (Node) tension_layer.gd
    ├─ Heartbeat (Node) heartbeat.gd
    └─ Thunder (Node) thunder.gd
```

- Each pooled 3D player: `area_mask = 32`, `attenuation_model = Inverse Distance`, `max_polyphony = 1`,
  doppler off, `attenuation_filter_cutoff_hz = 5000`, `attenuation_filter_db = -24`,
  `panning_strength = 1.0` (sound.md section 1). Per play: `stream`, `bus = clip.bus`, `volume_db`,
  `pitch_scale`, `max_distance = clip.max_distance`, `unit_size = clamp(clip.max_distance / 4.0, 1.0, 10.0)`,
  and `max_db = max(v, min(v + near_boost_db[clip.bus], near_ceiling_db))` with `v` = the voice's
  `volume_db` (clip level + caller offset); `max_db` is set again whenever `set_volume` changes `v`
  (sound.md section 1, the near-field rule; there is no global `max_db`).
- Stealing when a one-shot pool is full: the oldest voice whose stream is shorter than 1.5 s (a step, a
  click, a breath); only if there is none, the oldest voice of the pool. So a burst of small sounds never
  cuts a shriek, a slam tail or the pressure riser. Loops are never stolen; a loop that finds its pool
  full is refused with a warning (returns -1).
- Pausing. Pausable pools stop with the tree (the engine pauses their streams). `Loops2D` is `ALWAYS`
  because the beds must keep playing in `reading`; in state `paused` - and only then - the Director sets
  `stream_paused = true` on every `Loops2D` player, and clears it on leaving `paused`.
- On `Level.level_cleared`: fade out every voice in `Shots3D`, `Shots2D` and `Loops3D` over 0.3 s
  (`stop_all_voices(0.3)`, sound.md 9.5), then free them. `Loops2D` voices belong to the Director and
  follow the game state.
- Streams: `load(clip.file)` on first use (never for a `missing` clip), cached in `clip.stream`.
  `AudioStreamOggVorbis.loop = true` / `AudioStreamWAV.loop_mode = LOOP_FORWARD` is set in code when
  `clip.loop`. `preload_clips` loads 8 clips per frame.
- Fades are done by `SfxVoice` in `_process` (linear in dB, floor -60 dB), not with Tween nodes.
- Unknown bus in the manifest: `Master` + one warning.
- **End-state gate** (ground rule 8): while the gate is closed, `start_voice` returns -1 for every clip
  whose `bus` is not allowed. Closed for all buses from `DEATH_CUT_S` after `player_died` for
  `DEATH_SILENCE_S`; after that, and from `player_escaped` on, only `end_state_buses` are allowed. It
  opens again on `Game.run_requested` / `Game.title_requested`.

### 4.4 Room reverb zones

Each room has one `RoomVolume` (an `Area3D` on layer `rooms`). The level sets its built-in audio properties
from sound.md 2.2: `reverb_bus_enabled = true`, `reverb_bus_name`, `reverb_bus_amount`,
`reverb_bus_uniformity`. Godot then sends part of every `AudioStreamPlayer3D` whose **source position**
lies inside the area to that reverb bus - no code per sound. A sound made in the bathroom carries bathroom
reverb wherever the listener stands. Godot takes the first matching area it finds and ignores
`Area3D.priority` for this, so **no two rooms' boxes may overlap**. level_art A1.5 defines the boxes: each
room's rectangle grown 0.1 m to the centre line of its walls (plus three listed extra boxes), so neighbours
meet exactly on the centre line of every shared wall and doorway - touching, never overlapping, no gap. A
point exactly on a shared face belongs to the room that comes first in `Ids.ROOMS` (`Level.room_at` tests
in that order). The level test checks that no two boxes of different rooms intersect by more than 1 mm
(10.7). Non-positional
(2D) clips get no room reverb, which is why player-made world sounds are `spatial: "3d"` in the manifest
and body and UI sounds are 2D. At most 3 reverb buses.

### 4.5 Sounds behind closed doors, walls and floors

Occlusion is decided on the room graph, not by raycasts (stable, no flicker, cheap):
`Level.get_acoustic(listener_position, source_position)` with the listener = where the player **stands**:
`Game.player.get_feet_position()` lifted 0.3 m (so a standing player in the cellar, whose eye at y -1.0 is
above `FLOOR_SPLIT_Y`, still counts as on the cellar level; sound.md 2.3). With no player (the title
screen, a test fixture) the listener = the current camera position.

| Class | Meaning | What the backend does to the voice |
|---|---|---|
| `SAME_ROOM` | same room | plays on `clip.bus`; reverb send active |
| `OPEN_PATH` | another room on the same floor reachable through at most 3 open doors / openings, or the directly connected room up / down the open stairwell | `clip.bus`, volume + `open_path_gain_db`; reverb send active |
| `BLOCKED` | walls or a closed / locked door in between | plays on the **wall** bus; `area_mask = 0` (dry) |
| `OTHER_FLOOR` | other level, not directly connected | plays on the **floor** bus; `area_mask = 0` |

Wall / floor buses: if `wall_bus` / `floor_bus` are set, occluded voices use those two shared buses.
If they are empty (sound.md's choice) the backend creates, at startup, for every bus `B` that any 3D clip
in the manifest uses, two twin buses named `B.wall` and `B.floor`, each with one `AudioEffectLowPassFilter`
(cutoff, slope, resonance and bus volume from the exports) and `send = B`, so the category's own volume,
its ducks and its effects still apply. Classification happens when a voice starts, again every 0.25 s for
voices still playing, and immediately for all voices on `Level.door_state_changed` and
`Level.player_room_changed`. 2D clips are never occluded. This is what makes the stalker's footsteps dull
behind a closed door, open up when the door swings, and thump through the ceiling when the player is in
the cellar.

### 4.6 Bus mixer: hiding muffle, ducks, rain, the two end silences (`bus_mixer.gd`, `ALWAYS`)

**Hiding muffle.** The mixer drives the first `AudioEffectLowPassFilter` on `world_bus` (the layout puts
it in slot 0 with `cutoff_hz = 20500`; if none is found it adds one). It glides `cutoff_hz` over
`muffle_fade_s`: to `hidden_cutoff_hz[spot.kind]` (else `hidden_cutoff_default_hz`) on
`player.hiding_entered`, to `peek_cutoff_hz` while `PFLAG_PEEKING`, back to 20500 on `hiding_exited`, on
`tear_started` of the player's spot, and when a run starts. Buses outside `world_bus` are never muffled
(sound.md: `StalkerClose`, `Body`, `Tension`, `UI`).

**Ducks.** A duck is a temporary offset added to a bus volume; offsets on one bus add up, the sum is
clamped at -60 dB, fades are linear in dB. Each row of `ducks` is a `Dictionary`:
`{ "id": String, "start": String, "stop": String, "bus": StringName, "depth_db": float, "attack_s": float,
"hold_s": float, "release_s": float }`. `start` / `stop` are trigger strings:

| Trigger string | True / fires when |
|---|---|
| `cue:<cue_id>` | `Game.cue_fired` with that id |
| `sound:<group>` | `Sfx.sound_played` with that group |
| `state:<game_state>` | while `Game.state` is that state |
| `tension:<n>` | while the tension level (4.9) is >= n |
| `breath_hold` | while the player is hiding and `PFLAG_HOLDING_BREATH` |

A row with `hold_s >= 0` attacks on `start`, holds `hold_s`, releases (re-triggering restarts the hold).
A row with `hold_s = -1` stays down from `start` until `stop` fires - or, for the "while" triggers
(`state:`, `tension:`, `breath_hold`, which need no `stop`), for as long as the condition is true. Default
rows = sound.md 12.2:

| id | start | stop | bus | depth | attack | hold | release |
|---|---|---|---|---|---|---|---|
| D1 | `cue:s2_started` | `cue:s2_emerged` | `Ambience` | -50 | 0.3 | -1 | 4.0 |
| D2a / D2b | `sound:pistol_shot` | - | `Ambience` / `Footsteps` | -12 / -6 | 0.05 | 0.4 | 2.5 |
| D3a / D3b | `sound:bank_smash` / `sound:board_break_free` | - | `Ambience` | -8 | 0.05 | 0.5 | 1.5 |
| D4 | `tension:2` | - | `Ambience` | -6 | 0.5 | -1 | 3.0 |
| D5 | `breath_hold` | - | `Ambience` | -6 | 0.3 | -1 | 0.8 |
| D6 | `state:reading` | - | `Ambience` | -6 | 0.3 | -1 | 0.5 |

The emitter half of D1 (every emitter stops, then restarts with a 4 s fade) is done by the emitters
themselves (4.11). All ducks are released at once on `run_requested` / `title_requested`, and over
`ESCAPE_FADE_S` on `player_escaped`.

**Rain.** `rain_states` rows are `{ "on": String (a trigger string as above, or "reset"), "cutoff_hz": float,
"gain_db": float, "time_s": float }` and move the low-pass filter and the volume of `rain_bus`. Defaults =
sound.md 9.5: `reset` -> 1800 Hz, 0 dB, 0 s (applied on `run_requested` and `title_requested`);
`cue:front_door_opened` -> 7000 Hz, +6 dB, 1.0 s; `state:escaped` -> 20500 Hz, +6 dB, 0.5 s.

**Death** (sound.md 7.3, D7). At `DEATH_CUT_S` after `player_died`: `stop_all_voices(0.0)`, Director layers
included, and the gate closes for everything (4.3). `DEATH_SILENCE_S` later the Director starts the loop
`sfx_death_drone` (1.5 s fade in). Nothing else can sound: the gate, plus ground rule 8.

**Escape** (sound.md 9.5). On `player_escaped`: the gate closes for everything outside `end_state_buses`;
every voice on another bus, the tension layers and every room layer except the ones named in the export
`escape_layers` (default `{amb_rain: 0.0}`: group -> dB) fade out over `ESCAPE_FADE_S`; the named layers
glide to their dB in the same time; ducks release; the `state:escaped` rain row applies. At
`ESCAPE_DOOR_CREAK_S` the Director plays `sfx_escape_creak`. The rain keeps playing until the next
`run_requested` / `title_requested`.

### 4.7 How footsteps find the floor surface

Player and stalker both call `SurfaceProbe.probe(get_world_3d().direct_space_state, feet_position)` in
`_physics_process` at the moment a step lands. Floors are `FloorSurface` bodies carrying `surface_id`; a
rug is its own thin `FloorSurface` (`carpet`) lying on the wood floor, so the ray hits it first; the stair
ramp is a `FloorSurface` with `stairs`; an active `debris_patch` zone overrides the surface with `debris`.
The group played is `sfxp_footstep` + surface id (`footstep_wood`, `stalker_step_wood`...).
Creaky zones are smaller than a stride (0.6 m and 0.33 m against strides of 0.7-1.5 m), so they are not
left to the luck of where a step lands: both walkers also call `SurfaceProbe.creaky_at(...)` every physics
frame while moving and force a step the instant their feet enter one (5.1, 5.7).

### 4.8 Ambience system (`ambience_layers.gd`)

Three sources, all with `noise_loudness` 0:

1. **Room layers** (2D loops): every `RoomVolume` carries `ambience_layers` (group -> dB) from sound.md
   9.1. On `Level.player_room_changed` the layer set of the new room becomes the target: layers in both
   keep playing and glide to the new dB, new ones fade in, others fade out and stop, all over
   `ambience_fade_s`. Each layer plays on its own clip's bus (`amb_rain` on `Rain`, the room tones on
   `Ambience`). While `Level.player_room` is empty or unknown the last room's mix stays.
2. **Positional emitters** (3D): `SfxEmitter3D` nodes placed in the house (sound.md 9.2). They are
   occluded and reverberated like any voice, which is how the furnace works as a beacon and the fridge
   fades behind a closed door. The Director does not manage them (4.11).
3. **House settling** (P1; sound.md 9.3): exports `sfx_settle = house_settle`,
   `settle_interval_s = Vector2(18, 45)`, `settle_first_after_s = 20.0`, `settle_height_m = 2.4`
   (`settle_height_cellar_m = 2.0`), `settle_level_db = Vector2(-3, 3)`, `settle_quiet_after_search_s = 25.0`,
   `settle_stalker_clear_m = 6.0`, `settle_quiet_after_stir_s = 8.0`. When the timer runs out it plays one clip with `Sfx.play` at a random
   point (`RoomVolume.get_random_point()`) of a room adjacent to the player's, lifted by the height - but
   only if all of these hold, otherwise the timer simply restarts: state `playing`; tension level 0; not
   between `s2_started` and `s2_emerged`; not within `settle_quiet_after_search_s` of `first_search_ended`;
   the player is not hiding; player and stalker are not both on the cellar level; the point is farther
   than `settle_stalker_clear_m` from the stalker; not within `settle_quiet_after_stir_s` of the last
   cue `s1_stir`.

Game states: `title` -> layers of the room the title camera is in (it is the tracked node); `reading` ->
keeps playing under duck D6; `paused` -> paused (4.3); `dead` / `escaped` -> 4.6.

Run start (sound.md 9.5): 0.3 s after `Game.run_started` the Director plays the sash dropping shut behind
the player, with `Sfx.play` (no noise event) at `Level.get_by_id(&"window_utility")`: exports
`sfx_sash_drop = door_slam` (-6 dB, pitch 1.3) and `sfx_sash_rattle = window_rattle` (0 dB).

### 4.9 Tension layer and heartbeat (mechanism only; every number is sound.md 10 and 7.2)

`tension_layer.gd` plays no music: two looping drones and two one-shot textures from the sound-effect
pipeline, on the clips' own bus (`Tension`). It listens to `Game.stalker_state_changed`, the stalker's
`sub_step_changed`, `Game.cue_fired` and the player's hiding signals. Exports and defaults:

| Export | Default (sound.md 10) | Meaning |
|---|---|---|
| `tension_groups: Dictionary` | `{1: tension_low, 2: tension_high}` | layer index -> loop group. A layer's voice exists only while its target is not off |
| `tension_levels: Dictionary` | 0: `dormant`, `breakout`, `patrol`, `stagger`, `retreat`; 1: `investigate`, `search`; 2: `chase`, `attack` | stalker state -> tension level. The level picks the fade, drives duck D4 and gates settling |
| `layer_targets: Dictionary` | `investigate: [-16, off]`, `search: [-12, off]`, `inspect_own: [off, off]`, `inspect_other: [-12, off]`, `chase: [-14, -5]`, `attack: [-14, -3]`, every other state `[off, off]` | key -> target dB of layer 1 and layer 2 (`off` is stored as -80 and means faded out and stopped). `inspect_own` / `inspect_other` apply while the sub-step is `inspect` and `stalker.get_inspected_spot()` is / is not the spot the player is in |
| `fade_s: Dictionary` | `up_0_1: 2.0`, `up_1_2: 0.25`, `down_2_1: 2.5`, `down_1_0: 5.0`, `stagger: 0.4`, `inspect_own_in: 0.6`, `inspect_own_out: 1.5`, `s6_pause: 0.5` | fade time by kind of change |
| `layer1_trim_db`, `trim_near_m`, `trim_far_m` | 4.0, 3.0, 12.0 | layer 1 gains 0 dB at `trim_far_m` or more from the stalker, rising linearly to `layer1_trim_db` at `trim_near_m` |
| `s6_pause_hold_s` | 3.0 | on cue `s6_stair_pause` both layers go off (fade `s6_pause`) for this long, then return to the state's target |
| `sfx_sting` | `sting_spotted` | one-shot when the state becomes `chase` |
| `sfx_swell`, `swell_cooldown_s` | `tension_swell`, 20.0 | one-shot on cue `s6_started`, and when the state becomes `search` while the player is hiding in the room the stalker is in |

`get_level() -> int` on this node is what the mixer's `tension:<n>` trigger and the settling rule read.
At death the layers stop with everything else (4.6); on escape they fade over `ESCAPE_FADE_S`.

`heartbeat.gd` retriggers the one-shot `sfx_heartbeat` (`heartbeat`, 2D, on its clip's bus `Body`) every
`60 / bpm` s with `bpm = lerp(bpm_near, bpm_far, clamp((d - 1) / 9, 0, 1))`, `d` = distance from the player
to `Game.stalker`. Exports (sound.md 7.2): `bpm_near = 140`, `bpm_far = 70`; while hiding: volume from
`hidden_far_db = -8` (70 bpm) to `hidden_near_db = 0` (140 bpm), pitch 1.00 to `near_pitch = 1.08`,
`hold_breath_db = +5` on top while `PFLAG_HOLDING_BREATH`; not hiding (P1): `open_db = -10` when
`d <= open_range_m = 8` and the stalker is not `dormant` / `stagger` / `retreat`; otherwise off. The HUD
vignette beats on these plays through `Sfx.sound_played` (5.8), so there is one clock. P2: with
`Settings.vibration` and `d < 6`, `Input.vibrate_handheld(30)` on each beat.

### 4.10 Thunder (P1, `thunder.gd`)

Exports (sound.md 9.4): `sfx_thunder = thunder_roll`, `interval_s = Vector2(45, 80)`,
`level_db = Vector2(-2, 2)`, `quiet_after_search_s = 25.0`. When the timer runs out, and only if the state
is `playing`, it is not between `s2_started` and `s2_emerged`, not within `quiet_after_search_s` of
`first_search_ended`, and player and stalker are not both on the cellar level: `Game.cue(thunder_incoming)`,
0.3 s later play the group, `Game.cue(thunder_started)`,
`NoiseBus.set_mask(Balance.THUNDER_MASK, Balance.THUNDER_ROLL_S)`, then `Game.cue(thunder_ended)`.
If the group is not playable (thunder was cut) the scheduler does nothing at all: no cue, no mask.

### 4.11 `SfxEmitter3D` (level-placed sound source; a foundation class, listing in 3.9)

- `_ready` adds the node to the group `sfx_emitters`. It calls `Sfx` only (it holds no player node).
- `mode = loop`: holds a `Sfx.play_loop` voice at its position only while the listener (the viewport's
  current camera) is within the clip's `max_distance` + 2 m (checked twice a second, 0.5 s fades), so the
  house can contain more emitters than the pool has loop players. `mode = interval`: one `Sfx.play` at its
  position every `randf_range(interval_min_s, interval_max_s)` s; the first after a random part of one
  interval.
- It runs in game state `playing`, and in `title` only if it is in the tracked room
  (`Level.room_at(global_position) == Level.player_room`: the title screen has the foyer's emitters).
  It is a pausable node, so `reading` and `paused` freeze it.
- `stop_on_cue` -> `stop(stop_fade_s)` and the interval timer is held; `resume_on_cue` ->
  `start(resume_fade_s)`. The level sets `s2_started` / `s2_emerged` with 0.3 / 4.0 s on every emitter
  (sound.md 8.3: the S2 silence). `end_on_cue` (empty = unused) -> `stop(0.5)` and the emitter does not
  start again for the rest of the run; the level sets it to `front_door_opened` on `emit_foyer_door_wind`
  only (sound.md 9.2).
- Ground rule 8: it stops (0.5 s) on `Game.player_escaped` and at `DEATH_CUT_S` after `Game.player_died`.

### 4.12 Who plays which sound (no beat missed; the full hook list is sound.md Appendix A)

| Events (brief 6.3 and 6.1) | Package | Call |
|---|---|---|
| Player footsteps x 6 surfaces x 3 gaits, creaky board / tread, stance change, turn and sprint-stop scuffs, landing, winded panting, breathing (retriggered one-shots), held breath, pressure riser, exhale, gasp, startle, flashlight click / stutter / die / buzz (one-shots), battery swap | player | `play_noise` for EVENTs (loudness passed where 3.7 says so), `play` for the rest |
| Pistol draw, holster, shot (one clip, no separate tail), ear ring, dry fire, reload layers, shell casing | gun | `play_noise` / `play` |
| Door quick / slow open and close, latch, locked rattle, unlock, door shoved by the stalker; `door_cellar`: padlock rattle, **S2 blows, splinter, burst, padlock skitter** (on the stalker's cues); `door_front`: tried by hand, pry start (first hold of a board only), pry strain, board free and drop, deadbolt, drag; drawer and cabinet quick / slow; light switch (also on a burst light), bulb flicker and pop; pickups, refused pickup, note paper; window rattle, back-door rattle; hiding spot enter / exit / peek / torn open per kind; bank wind-up, smash, key drop | interactables | `play_noise` for EVENTs, `play` for stalker-caused and layered ones |
| Stalker footsteps per surface, stair treads, its creaks, throat clicks, inhale, joint, hiss, hand drag, snarl, shriek, attack, stagger scream, retreat, its two breath loops (dormant at the cellar door, moving, at the slats), **S1 stir + hasp rattle**, first inhale at S2 t = 7.0, death crack | stalker | `play` / `play_on` / `play_loop_on` (all loudness 0) |
| Room layers, house settling, thunder, tension drones and stingers, heartbeat, death drone, escape rain and door creak | audio_runtime | internal |
| Positioned emitters | level places `SfxEmitter3D` nodes (foundation class) | `play_loop` / `play` |
| Button taps, confirm, note close | ui | `play` (2D, on an unpaused bus) |

One owner per sound: the S2 blows and the burst belong to `CellarDoor` and nothing in the stalker package
plays them; the S1 stir and the hasp rattle belong to the stalker and `CellarDoor` only moves on that cue.

### 4.13 Audit (`scenes/tools/audit_sfx.tscn`)

Headless tool. (1) Manifest: unique ids, required fields and ranges, `file` path matches
`res://assets/audio/sfx/<category>/<id>.(wav|ogg)`, `.ogg` iff `loop`, bus exists in the bus layout, audio
file exists. (2) Hooks: instantiates every `.tscn` under `res://scenes/` (not `test/`, not `tools/`) without
adding it to the tree, walks all nodes, reads every property named `sfx_*` (must be empty or a manifest
group) and `sfxp_*` (prefix + each of the 6 surface ids must be a group), and every exported `Dictionary`
or `Array` property whose name ends in `_groups` or `_layers` (`tension_groups`, `fallback_groups`,
`ambience_layers`, `escape_layers`: every `String` / `StringName` key and value in them, one level of nested
dictionaries included, must be a manifest group, except the keys `group`, `volume_db`, `pitch`).
(3) Reports manifest groups that no hook references, and every referenced group that is not playable
(`Sfx.is_playable` false: all its files are missing and it has no fallback). Prints a table; exit code 1
on any error when run with `-- --strict`.

---

## 5. Components

How a thing looks (sizes, colours, poses, timings of motion) is level_art.md's; how it sounds is
sound.md's. Each component below reads the sections named for it and puts every such value in an export.

### 5.1 Player (`scenes/player/player.tscn`; reads brief 5 and 7, sound.md 3.1, 6, 7, level_art B2.4, B2.5, B4, B5.2)

```
Player (CharacterBody3D) player.gd [PlayerBase]    layer 4, mask 11; group "player"
├─ Body (CollisionShape3D)        CapsuleShape3D r 0.30, h 1.75 (1.10 crouched), centre at h / 2
├─ Headroom (ShapeCast3D)         sphere r 0.28 cast from y 0.82 to y 1.47, mask 3: blocks standing up
├─ Head (Node3D) player_head.gd   y = eye height (1.60 / 0.95); pitch, head bob, shake, recoil here; yaw on Player
│   └─ Camera (Camera3D)          current; near 0.05; fov and far from LookSettings (68, 30 m);
│       │                         cull_mask = every layer except 15 (`hidden_from_player`)
│       ├─ Glow (OmniLight3D)     the player glow (level_art B2.4): no shadow, light_specular 0,
│       │                         omni_attenuation 1.5, cull mask all layers; colour / energy / range from LookSettings
│       └─ Viewmodel (Node3D) viewmodel.gd
│           ├─ TorchHand (Node3D)            rest pose: lens at (-0.10, -0.11, -0.22) in camera space, toed in 1.5 deg
│           │   ├─ Meshes (Node3D)           sleeve, fist, thumb, torch body, head, switch, Lens (level_art B5.2);
│           │   │                            every mesh: layers = 14 only, cast_shadow off, material `viewmodel_atlas`
│           │   │                            (Lens: `flat_lens_on` while lit, a dark atlas cell when off)
│           │   ├─ Flashlight (SpotLight3D) flashlight.gd    at the lens; the only shadow caster in the game
│           │   ├─ HandFill (OmniLight3D)    energy 0.4, range 0.5 m, cull mask layer 14 only; on while the torch shines
│           │   └─ BeamDust (P2)             instance of scenes/fx/beam_dust.tscn
│           └─ WeaponMount (Node3D)          scenes/gun/pistol.tscn is instanced here at integration (section 11)
├─ Movement (Node) player_movement.gd
├─ Footsteps (Node) player_footsteps.gd
├─ Interaction (Node) player_interaction.gd
├─ Hiding (Node) player_hiding.gd
├─ Breath (Node) player_breath.gd
└─ Death (Node) player_death.gd
```

`player.gd` applies yaw (unlimited; limits replaced while hiding), owns the flag dictionary, and forwards.
Components talk to each other only through `PlayerBase` signals / getters. All brief 5.1-5.3 and 7 numbers
are exports on the component that uses them.

**Head** (`player_head.gd`): pitch +/-75 degrees. Head bob: on every `stepped` the camera dips and
returns over the step interval - `bob_walk_m = 0.02`, `bob_sprint_m = 0.04`, `bob_crouch_m = 0.012`, nothing
while idle. `add_recoil(pitch_degrees, recover_s)`: instant pitch kick that eases back. `add_shake(roll_degrees,
duration_s)`: one roll kick that decays to zero in `duration_s`; kicks do not stack beyond the largest.
The player gives itself `add_shake(0.4, 0.15)` on the cues `s2_blow_1`, `s2_blow_2` and `s2_burst`
(felt anywhere in the house); doors call it when the stalker shoves them nearby (5.6).

**Glow**: energy = `look.glow_energy * Settings.brightness`, halved while `is_hiding()`; updated on
`Settings.changed`, `hiding_entered`, `hiding_exited`. It is never switched off while playing.

**Viewmodel** (`viewmodel.gd`): shows the `Meshes` of the torch hand only while `Game.state` is `playing`
or `paused` and the player is not hiding (never on the title screen, while reading, or dead); it hides
meshes only, never the lights. Motion (level_art B5.2, exports): trails camera rotation by 0.05 s (max
offset 0.01 m); bobs on `stepped` (0.006 m walk, 0.012 m sprint); drifts 0.002 m at 0.25 Hz; click dip
0.005 m for 0.08 s; battery swap: out of frame by 0.2 s, back at 1.8 s; sprint: drops 0.03 m and tilts
15 degrees outward (the beam swings with it). The `Lens` mesh uses `flat_lens_on` while the light shines
and the torch head's black otherwise. The right hand and the pistol are the gun package's (5.5).

**Movement state machine** (`movement_state`, ids of brief 4):

| Transition | When |
|---|---|
| `idle` <-> `walk`, `crouch_idle` <-> `crouch_walk` | `Controls.move` zero / non-zero |
| `walk` -> `sprint` | `sprint` pressed, moving, stamina > 0, not winded, not `busy` |
| `sprint` -> `walk` / `idle` | stick released, `sprint` pressed again, stamina 0 (-> winded 4 s), a hold action starts |
| standing state -> crouch state | `crouch` pressed (0.25 s transition; cancels sprint) |
| crouch state -> standing state | `crouch` pressed and `Headroom` clear; `sprint` pressed also stands up (then sprints) |
| any -> `hiding` | `enter_hiding(spot)` |
| `hiding` -> `crouch_idle` (under_bed) or `idle` | exit finished |
| any -> `dead` | `Game.player_died` |

Velocity: digital speed of the state along the camera-relative stick direction; accelerate to full in
0.15 s, stop in 0.12 s; gravity 20 m/s2; `floor_snap_length = 0.3`, `floor_constant_speed = true`,
`floor_max_angle = 46 deg` (stair ramp). `busy` or `Game.state != playing` -> no movement. Stance change
plays `sfx_cloth` as an EVENT of 0.02. Winded: 4 panting noises (0.20), one per second.

**Footsteps** (`player_footsteps.gd`; layers, pitches and levels per gait are sound.md 3.1):

1. *Stride.* While on the floor and moving, add the horizontal distance travelled to an accumulator; the
   stride is 1.0 / 1.5 / 0.7 m (`walk` / `sprint` / `crouch_walk`), and on surface `stairs` 0.667 / 1.0 /
   0.333 m (exports `strides`, `stairs_strides`; sound.md 3.1: 6 / 4 / 12 steps a flight, loudness per
   step unchanged). When it reaches the stride: subtract the
   stride and land a step. The accumulator is not cleared when the player stops; when movement starts
   after 1.0 s or more of standing still it is raised to at least half a stride, so the first step comes
   early. Stop step (sound.md 3.1): when a `walk` or `crouch_walk` stops (horizontal speed under 0.2 m/s
   for 0.12 s) with half a stride or more accumulated, land one normal step of that gait and set the
   accumulator to 0; with less, nothing plays and the accumulator is kept.
2. *A step.* `SurfaceProbe.probe` -> `Sfx.play_noise(sfxp_footstep + surface, feet, self,
   Sfx.get_noise_loudness(group) * factor)` with factor 1.0 / 2.4 / 0.3, the gait's volume and pitch, the
   alternate-foot pitch and the cloth layer of sound.md 3.1; then emit `stepped`.
3. *Creaky zones are never missed and never doubled.* Every physics frame while moving on the floor, call
   `SurfaceProbe.creaky_at(space, feet)`. The frame the feet enter an active `creaky_board` /
   `creaky_tread` that is not the zone they were in on the previous frame and that has not creaked in the
   last 0.5 s: land a step at once (as in 2), add `Sfx.play_noise(sfx_creak_board or sfx_creak_tread, feet,
   zone, triple[gait])` with the brief's triples (0.08 / 0.30 / 0.45 and 0.10 / 0.32 / 0.50), and set the
   accumulator to 0. Ordinary steps taken while still inside that zone add no second creak. Leaving the
   zone re-arms it. So one crossing = exactly one creak, at the moment of stepping on the board, whatever
   the stride phase; standing still on a board is silent.
4. *Extras of sound.md 3.1*, all exported: turn scuff (`sfx_scuff`, EVENT 0.02; on `debris` the surface
   group at -8 dB, still 0.02; crouched: cloth layer, no event), sprint-stop scuff (LAYER), landing after
   0.25 s or more off the floor (surface group, sprint loudness), and the bump (slide-collision normal
   against the velocity, dot below -0.7, at 2.0 m/s or more, cooldown 1.0 s): walking = `sfx_cloth` and
   `sfx_scuff` as LAYERs, no event; sprinting = the pending step lands at once as one ordinary `sprint`
   step (EVENT) and the accumulator is set to 0.

**Signals other packages rely on**: everything in `PlayerBase`. Tutorial requests from the player:
`tut_sprint` (first sprint), `tut_door` / `tut_hide` (first time such a target is acquired), `tut_peek`
(first `hiding_entered`), `tut_battery_swap` (first time charge < 20 % with a spare).

**End states** (ground rule 8): on `Game.player_escaped`, and at `DEATH_CUT_S` after `player_died`, the
footsteps, breath and flashlight components stop all timers and play nothing more.

### 5.2 Interaction (`player_interaction.gd`)

Targeting, at 15 Hz in the physics frame, only while `playing`, not hiding, not `busy`:

1. Ray from the camera along its forward, 1.8 m, mask 19. If the collider resolves through
   `Interactable.find_for(collider)` to an interactable with `can_interact(player)` -> target.
2. Otherwise: of all `Level.get_interactables()` with `can_interact`, focus position within 1.8 m of the
   camera and within 10 deg of its forward, take the smallest angle whose line of sight is clear: a ray
   from the camera to a point 0.05 m short of the focus position, mask 19, that hits nothing or hits a
   collider of that same interactable.
3. Emit `interaction_target_changed` on change (null when none).

INTERACT button (`Controls` action `interact`), by `target.get_kind(player)`. Nothing ever happens on the
press itself - that is what makes a look flick that started on the button harmless (brief 9.2):

| Kind | While held | On `action_released` | On `action_cancelled` |
|---|---|---|---|
| `TAP` | - | `interact(player, quick)`, whatever the held time | nothing |
| `QUICK_SLOW` | at `TAP_MAX_S` (0.3 s): `interact(player, slow)`, once - or `quick` if the player is sprinting | before 0.3 s: `interact(player, quick)` | nothing |
| `HOLD` | from the press: `hold_progress_changed(held_time / duration)` so the ring starts at once. At 0.3 s: `hold_begin`, set `busy`, cancel sprint, `hold_tick(player, 0.3)` (the first 0.3 s count), then `hold_tick(player, delta)` every physics frame | `hold_end` if the hold had begun and is not finished; clear `busy`. Before 0.3 s: nothing happened | nothing (a cancel can only come before 0.3 s) |

A `HOLD` also ends (`hold_end`) if the target is lost or `can_interact` turns false. The target acted on
is the one under the reticle at the moment of the release (TAP, quick) or at 0.3 s (slow, hold).
The total time of a hold is still exactly the brief's (3.0 s per board...): only its noise comes 0.3 s
after the thumb lands.

### 5.3 Flashlight (`flashlight.gd`, on the `SpotLight3D`)

State: `charge_s` (0-150), `wanted_on`, `swapping`, `relight` (dark zone). The light shines
(`PFLAG_FLASHLIGHT_ON`) only if `wanted_on and charge_s > 0 and not swapping and not in the dark zone and
not hiding and not dead`.

| Behaviour | Implementation (sounds: sound.md 6; looks: level_art B2.5) |
|---|---|
| Toggle | `flashlight` released before 0.5 s -> flip `wanted_on`; `sfx_click` as an EVENT of 0.04 (also when the battery is empty: click only). A hold of 0.5 s or more with no spare also toggles, on release - the button never does nothing |
| Swap | `flashlight` held 0.5 s with a spare: `swapping` 2.0 s (light off; one EVENT of 0.10 on `sfx_cap` at the start, then the layers of sound.md 6), then `Inventory.remove_item(battery)`, `charge_s = 150`, back at 110 % for 0.1 s |
| Drain | only while shining; emits `battery_changed` on every 1 % step and on spare changes |
| Low (< 20 %) | energy x 0.55, colour #FFD9A0; dropouts of 0.1-0.3 s every 2-5 s, each with one `sfx_stutter` (no noise event) |
| Empty | 0.6 s gutter in hard steps 100, 60, 15, 40, 10, 0 % with the colour sliding to #FF9A4A; `sfx_die` (EVENT 0.04); `wanted_on = false` |
| Stalker near | while shining, `Game.stalker` on the same `Level.floor_at` and within 7.0 m measured horizontally (XZ): energy jumps at random between 45 % and 95 % in steps lasting 0.03-0.12 s and `spot_angle` twitches +/-1 degree. Every 0.35-1.1 s (random) one step is forced down to 45 % and the one-shot `sfx_buzz` plays with it, at -8 dB when it is 7 m away rising linearly to 0 dB at 2 m. `flashlight_buzz` is a one-shot retriggered per dip, never a loop; not a noise event |
| Dark zone | Entering while shining: `relight = true`, the 0.6 s gutter (`sfx_stutter` at 0, 0.2, 0.4 s; `sfx_die` EVENT 0.04 at 0.6 s), then dark; `Game.show_thought(think_dark_zone)` the first time. Entering with the light off: `relight = false`. The button inside: `sfx_click` (EVENT 0.04), `sfx_stutter` 0.15 s later and a 0.15 s glimmer at 12 % energy, colour #FF9A4A - and it changes no stored state (`wanted_on` and `relight` stay as they were). No drain inside. Leaving: if `relight` and `charge_s > 0` the light snaps on at 100 % with one 0.05 s dip and `sfx_click` (no noise event) - brief S5: it relights by itself exactly when it was on at entry. Export `relight_on_exit = true` |
| Hiding | forced off on `enter_hiding`; `wanted_on = false` (stays off on exit) |
| Death | `sfx_die` (layer) and off at `DEATH_WRENCH_S` |

Light node (exports, defaults from level_art B2.5): `spot_angle = 24`, `spot_angle_attenuation = 0.7`,
`spot_range = 16`, `spot_attenuation = 1.0`, colour and energy from `LookSettings`, `shadow_enabled = true`,
`shadow_bias = 0.05`, cull mask all layers, `light_projector` = `flashlight_cookie` (P1; export
`use_cookie`; when off, `spot_angle_attenuation = 1.2`). The light's direction trails the camera with a
0.07 s smooth lag and each `stepped` kicks it 0.4 degrees (1.2 sprinting).

### 5.4 Hiding and breath (`player_hiding.gd`, `player_breath.gd`)

`enter_hiding(spot)` (called by the spot's `interact`): reject if already hiding or `busy`. Sequence:
state `hiding`; flashlight and pistol forced off; body collision off (`collision_layer = 0`,
`collision_mask = 0`); `spot.begin_enter(self)`; over the kind's `enter_s` move the whole player to
`spot.get_view_transform()` (origin minus eye height) and the head to the kind's eye height; then
`spot.finish_enter(self)` and emit `hiding_entered`. Look is clamped around the view direction to the
kind's yaw / pitch limits. `exit_hide` action: `spot.begin_exit(self)`, move to `get_exit_position()` over
`exit_s`, restore collision, `spot.finish_exit(self)`, emit `hiding_exited`. Once the spot emits
`tear_started` the player can no longer leave or peek (death follows `Balance.TEAR_OPEN_S` after it).

What the player sees from inside is not 3D geometry: the spot hides its own front from the player camera
(render layer 15, 5.6) and the HUD draws the slats / vents / bed edge as a full-screen overlay (5.8).

Peek (`peek` held): `PFLAG_PEEKING`; `spot.begin_peek()`; over 0.3 s blend the eye pose toward
`get_peek_transform()`, widen the yaw limit, drive `spot.set_peek_amount`; release reverses in 0.2 s and
calls `spot.end_peek()`.

Breath (`hold_breath` held, only while hiding): capacity 7.0 s; refill starts 0.5 s after release, empty to
full in 4.0 s; at 0: gasp (`Sfx.play_noise(sfx_gasp, eye, spot)`, 0.35), emit `gasped(spot)`, 2.0 s
lockout. `PFLAG_HOLDING_BREATH` while held; `breath_changed` every frame it changes.

Breathing sounds (`player_breath.gd`) are **single clips retriggered by timers - there is no breathing
loop** - with the groups, rates and levels of sound.md 7.1, all exported; none is a noise event except the
gasp: `sfx_breath` every 2.2-2.8 s while hiding and not holding (1.6-2.0 s when the stalker is within 4 m;
every 1.2 s during the gasp lockout); `sfx_breath` every 2.6-3.4 s at -8 dB while not hiding with the
stalker within 6 m on the same level and not `dormant` / `stagger` / `retreat`; `sfx_hold_in` once when
HOLD BREATH goes down, then no breath clip at all while held; one `sfx_pressure` riser when breath falls
to 40 % (volume rising to +10 dB by empty, 0.15 s fade-out if released); `sfx_release` on letting go with
breath left, and at -4 dB when a chase ends without a kill; `sfx_startle` (P2) per sound.md 7.3.

### 5.5 Gun (`scenes/gun/pistol.tscn`, package `gun`; reads brief 5.4 and 6.6, sound.md 5, level_art B5.1 and B5.3)

```
Pistol (Node3D) pistol.gd
├─ Meshes (Node3D)            right hand, sleeve and the pistol of level_art B5.1; layers = 14 only, cast_shadow off,
│                             material `viewmodel_atlas`; shown only while drawn
├─ Muzzle (Marker3D)
├─ MuzzleFlash (Node3D) muzzle_flash.gd
│   ├─ Light (OmniLight3D)    #FFD9A0, energy 6.0, range 8 m, no shadow, all layers, 0.3 m in front of the camera; on 0.08 s
│   └─ Sprite (Node3D)        three quads, material `muzzle_flash` (additive), random roll per shot, visible 0.05 s
├─ Casing (FxBurst)           instance of scenes/fx/casing_speck.tscn
└─ Impact (FxBurst)           P1: instance of scenes/fx/impact_specks.tscn, played at the hit point
```

It finds its player with `Game.player` and never names a player class. Magazine count lives here and is
mirrored with `player.set_magazine`. Poses (rest pose with the muzzle at (0.07, -0.10, -0.24) in camera
space, draw, holster, fire kick, dry-fire dip, slide lock, reload drop, sprint tilt) are level_art B5.1's,
exported; the same sway / bob / drift numbers as the torch hand. Internal states:

| State | Enters when | Leaves |
|---|---|---|
| `absent` | start | `Inventory.item_added(pistol)` -> `holstered`, magazine = 2 |
| `holstered` | | `pistol` pressed and allowed -> `drawing` (0.4 s, noise 0.05) -> `ready`; sets `PFLAG_PISTOL_DRAWN` |
| `ready` | | `fire` -> shot or dry click, then `cooldown` 0.6 s; `reload` with reserve > 0 and magazine < 4 -> `reloading`; `pistol` -> `holstering` (0.3 s, noise 0.05) |
| `reloading` | | 2.2 s, `PFLAG_RELOADING`, noise 0.25; then move rounds from `Inventory` `ammo`; cancelled by sprint or hiding |

Not allowed (brief 5.4): while `hiding` (auto-holster instantly, no sound), `sprint`, `reloading`,
`Game.state != playing`. Shot: `Sfx.play_noise(sfx_shot, muzzle, player)` (1.0) plus the layers of
sound.md 5; muzzle flash; `player.add_recoil(3.0, 0.3)`; the casing sound 0.5 s later at the feet (0.06;
`sfx_casing_soft` on `carpet`, else `sfx_casing_hard`). Hit test: for each of
`Game.stalker.get_aim_points()` - within 18 m, angle to the camera forward <= 4 deg, ray camera -> point
with mask 3 hits nothing - then `Game.stalker.apply_hit(camera_position)` once. Empty magazine: dry click
(0.10). Nothing fires or sounds after the end states (ground rule 8).

### 5.6 Doors and other interactables (package `interactables`; reads brief 2, 5.2, 6.3, 7, sound.md 4, level_art A2, A4, A5, B4)

The scenes are generic; everything that differs between two instances is an export that the level sets
from level_art's tables (the full override list is in section 7). Exports are applied in `_ready`
(no `@tool` scripts). Scene conventions the level relies on:

| Scene | Origin and axes | Children the contract uses |
|---|---|---|
| `door.tscn`, `cellar_door.tscn`, `front_door.tscn` | centre of the doorway on the floor; opening spans local x -0.45..+0.45, 2.05 m high; +Z = `room_a` side, -Z = `room_b` side | `Hinge/Leaf` (`AnimatableBody3D`, box 0.9 x 2.05 x 0.05; front door 0.06 thick), `Focus` (handle, y 1.0), `LightStrip` (door.tscn) |
| `drawer.tscn` | centre of the drawer front, closed; slides 0.35 m along local -Z | `Slide/Contents` (Marker3D), front collider on layer 16 |
| `cabinet.tscn` | centre of the cabinet door, closed; hinged | `Hinge`, `Contents` |
| `pickup_*.tscn`, `note.tscn`, `piggy_bank.tscn` | resting point of the object | collider on layer 16 |
| `light_switch.tscn` | on the wall at 1.3 m, -Z out of the wall | export `bulb_path: NodePath` to a `ceiling_bulb.tscn` instance |
| `ceiling_bulb.tscn` | the fixture position on the ceiling | `Fixture` (meshes), `Light` (OmniLight3D, no shadow, 0.15 m below the origin), `Specks` (FxBurst) |
| `hiding_*.tscn` | floor centre of the front face; -Z points out into the room; the body of the spot occupies +Z | `Shell`, `Front`, `ViewAnchor`, `PeekAnchor`, `ExitPoint`, `InspectPoint` (placed from exports) |
| `inspect_*.tscn` | on the prop | collider on layer 16 |

Every mesh in these scenes is on render layer 1 (`dynamic`) unless stated.

**Door** (`QUICK_SLOW`). States `closed`, `open`, `locked`, `broken`; internal `moving` flag.

| Export | Default | Meaning |
|---|---|---|
| `hinge_side` | `"left"` (`"left"` = hinge at local x -0.45, `"right"` = +0.45) | the jamb the leaf pivots on |
| `swing_side` | `"room_a"` | the room the leaf swings into. Fixed per door, like a real door (level_art A2: every ordinary door swings into the room, parked against a named wall); it never depends on who opens it |
| `open_angle` | 90.0 | degrees (`door_front`: 80) |
| `sag_degrees` | 1.5 | the leaf hangs this far out of true |
| `creak_pitch` | 1.0 | multiplies the pitch of every creak of this door: slow, quick, close, and the one under a shove (sound.md 4.1 gives the six values) |
| `leaf_material` | `door_panel` | material id of the leaf, loaded from `assets/materials/` (`door_study`: `door_panel_study`) |
| `strip_light_id`, `strip_side` | `&""`, `"room_b"` | light strip: id of the `LightBase` whose light leaks under this door, and the room whose floor it lies on |

| Action | Time | Sound group hook / noise | Result |
|---|---|---|---|
| `interact(quick)` on `closed` | 0.35 s | `sfx_open_quick` 0.45 | `open` |
| `interact(slow)` on `closed` | 1.8 s, completes on its own | `sfx_open_slow` 0.10 | `open` |
| `interact(quick)` on `open` | 0.35 s | `sfx_close_quick` 0.55 (the slam, at 0.30 s) | `closed` |
| `interact(slow)` on `open` | 1.8 s | `sfx_close_slow` 0.10 | `closed` |
| any on `locked`, key not held | - | `sfx_locked` 0.30 + thought line | - |
| any on `locked`, `required_key` held | 1.0 s | `sfx_unlock` 0.15 | `closed`; `Game.set_flag(study_unlocked)` for `door_study` |
| `force_open(by)` (the stalker's blow lands) | 0.3 s swing | `sfx_shoved` + `sfx_swing_fast` (in `chase`: `sfx_shoved` + `sfx_splinter`), all loudness 0 | `open` at once (sight and sound open on the blow); if the player is within 6 m, `Game.player.add_shake(0.3, 0.1)` |

The layers and times inside each action (latch, creak, slam) are sound.md 4.1's cue sheet.
Leaf collision: layer 2 only while `closed` / `locked` (it blocks bodies, sight and bullets); layer 16 while
moving or `open` (the interact ray can still hit it to close it, nothing collides with it); 0 when `broken`.
A door is not interactable while `moving`. Prompts: `open` / `close` / `unlock`.
`LightStrip` (a 0.86 x 0.02 m quad on the floor on `strip_side`, material `flat_light_strip`): hidden when
`strip_light_id` is empty; otherwise it is visible in every frame in which `light.get_brightness() >= 0.5`,
so it shows only while that light is on, blinks with a dying bulb and is gone for good when it bursts.

**CellarDoor** (`cellar_door.tscn`; children `Focus` (on the padlock and hasp, level_art A2), `Padlock`,
`LeafSplit` (the split-plank look), `Broken` (the
two leaf halves, the jamb strip and the fallen padlock at their level_art A2 places, hidden), `Dust`
(FxBurst `ceiling_dust` at the door head), `Splinters` (FxBurst `splinter_burst`, thrown to the `room_a`
side)). Starts `locked` (padlocked): interact -> `sfx_locked` (`padlock_rattle`) 0.30 +
`think_cellar_padlock`; never unlockable. It is the single owner of everything the door does in S1 and S2:

| Cue | What `CellarDoor` does |
|---|---|
| `s1_stir` | visuals only (the stalker plays the sound): `Padlock` swings +/-20 degrees for 0.6 s, the leaf jolts 1 cm toward `room_a`, `Dust.play()`, and `Level.get_by_id(&"light_kitchen")` gets `dip(0.8, 0.15)` if it is on (export `dip_light_id`) |
| `s2_blow_1` | `Sfx.play(sfx_blow, ...)`; leaf jolts 3 cm |
| `s2_blow_2` | `sfx_blow` at +2 dB, pitch 0.94, plus `sfx_splinter`; leaf jolts 3 cm; `LeafSplit` shown |
| `s2_burst` | `sfx_burst`; `break_open()`: leaf hidden, `Broken` shown, state `broken`; `Splinters.play()`; 0.25 s later `sfx_padlock_skitter` at the fallen padlock |

**FrontDoor** (`HOLD`). Hinge and swing as exports (level_art A2: hinge on the west jamb, swings into the
foyer, stops at 80 degrees). Steps in order, each a hold:

| Step | Needs | Duration | Noise | On finish |
|---|---|---|---|---|
| Board 3, 2, 1 (top first) | `crowbar` | 3.0 s each; progress is kept when the hold is released | `sfx_pry_start` as a noise event (brief: 0.30) only in a `hold_begin` that finds the board's progress at 0; a `hold_begin` on a part-pried board plays only `sfx_pry_strain` with `Sfx.play` - no noise event. `sfx_board_free` (0.90) when it comes free | `Game.set_flag(boards_left, n - 1)`; the board is tossed aside: in 0.4 s it moves to its rest pose (export `board_rest_points`: three local positions the level sets from level_art A2 - standing on end against the foyer wall, where no foot can land on it) with `sfx_board_drop`; `BoardDust` FxBursts play at both nail ends |
| Deadbolt | `key_front_door` | 1.5 s; restarts from zero if released | `sfx_deadbolt` (0.20) at every `hold_begin` | `deadbolt_unlocked` |
| Drag open | - | 2.0 s; restarts from zero if released | `sfx_drag` (0.50) at every `hold_begin`; the first `hold_begin` of this step also fires `Game.cue(front_door_started)` | state `open`; `Game.cue(front_door_opened)` |

`keep_hold_progress` is true only while a board is the current step. While the current step's requirement
is missing, `get_kind` returns `TAP`: the tap plays a noise event of 0.30 (brief 6.3: `door_front` tried
by hand) - `sfx_boards_tried` (`board_pry_start` at pitch 0.8) while boards are on, `sfx_locked`
(`door_locked_rattle`) once they are gone (sound.md 4.3) - jolts the leaf 5 mm twice in 0.3 s and shows
`think_boards` / `think_deadbolt`. A hold released early plays its release layer with `Sfx.play`, no
noise event: `sfx_pry_slip`, `sfx_deadbolt_back`, `sfx_drag_back` (sound.md 4.3). First interaction of a run also
calls `Game.show_objective(obj_front_door)`. `can_be_forced()` is always false. Every noise event of this
door passes the door node itself as `source` (the stalker's answer depends on it, 5.7).
`ExitTrigger` (`Area3D`, mask 4) with exports `exit_trigger_offset` / `exit_trigger_size`, which the level
sets so the box is level_art A3's (across the front threshold strip): it calls `Game.escape()` when the player
body enters it and the door is `open`. Prompts `pry` / `unlock` / `drag_open`.

**Storage** (`QUICK_SLOW`; drawer or cabinet): quick 0.25 s (0.30), slow 1.2 s (0.06), same gestures
close it. Export `front_size: Vector3` sizes the front mesh and its collider (level_art A4 gives each
drawer's size). A storage owns what is in it:

- At `_ready` it collects every `Pickup` whose `container_id` is its `instance_id`, re-parents it under
  `Contents` keeping the pickup's global transform (the level places pickups at level_art's absolute
  positions, which are inside the closed drawer), hides it and disables its collider. Contained pickups
  are never targets of their own.
- Closed: prompt `open`. Open and not empty: the storage is a `TAP` with prompt `take`; the tap takes the
  next item (`Inventory.add_item`, the pickup's sound and noise, the pickup is freed). If the item cannot
  be carried (`Inventory.can_add` false): prompt `carry_full`, the tap plays `sfx_refused` and nothing
  else changes. Open and empty: `QUICK_SLOW` again with prompt `close`. So a drawer with something in it
  can never be closed on the item by mistake, and the item never fights the drawer front for the reticle.

**Pickup** (`TAP`): `item_id`, `amount`, `container_id`. `interact` -> `Inventory.add_item`; if added:
`sfx_pickup` + noise (generic 0.03, key 0.06, crowbar 0.25), then `queue_free`; if refused: prompt
`carry_full`, `sfx_refused`. A pickup whose `container_id` names a `Breakable` (`key_study` in
`piggy_bank`) is hidden and unavailable until the bank breaks, then appears where the level put it
(level_art A5.2's position on the floor) - it is not moved. **Note** (`TAP`): `sfx_pickup` (`note_pickup`,
0.03) with `play_noise`, `Game.open_note(instance_id)`, then hides itself.

**LightSwitch + CeilingBulb**: `interact` flips `off` <-> `on` unless `burst`; the switch always clicks
(`sfx_switch`, EVENT 0.05), also when the light is burst. `CeilingBulb` exports, set per light from
level_art A5.4: `room_id`, `light_range`, `light_energy`, `light_color`, `light_attenuation = 1.2`,
`cull_mask = 0` (0 = automatic: the room's render layer + layer 1; the fixture meshes go on the room's
layer), `fixture` (`cone_shade`, `glass_dome`, `three_arm`, `bare_tube`, `paper_globe`, `fringed_shade`,
`green_pendant`: which child of `Fixture` is shown), `flutter = false` (`light_bathroom`: +/-8 % energy
in random 6-12 Hz steps and a 0.1 s dropout every 3-7 s; cosmetic, it still counts as `on`).
Looks (level_art A5.4): off = dull bulb mesh; on = unshaded bulb mesh + light; dying = energy jumping
between 0.15 and 1.0 of normal at 20 Hz with the mesh blinking; `burst` = one 0.05 s flash at 2.5x, then
dark for good, bulb mesh swapped for the stub, `Specks.play()`. `dip(ratio, duration_s)` multiplies the
energy for that time. `get_brightness()` reports the current factor (0-1). Sounds per sound.md 4.5
(`sfx_flicker` idle buzz and dying ticks, `sfx_burst`). Every state change calls
`Level.notify_light_state(self)`.

**HidingSpot** (`TAP`, prompt `hide`): `interact` -> `actor.enter_hiding(self)`. Not interactable while
occupied.

| Export | Default | Meaning |
|---|---|---|
| `size` | per scene | width, height, depth of the body (level_art A5.1 footprint) |
| `view_anchor_offset` | per kind | local position of `ViewAnchor` (level_art's hidden-camera point; y = the kind's eye height) |
| `exit_offset` | (0, 0, -0.5) | local position of `ExitPoint` = the stand point (where the player stood to get in, and steps out to) |
| `inspect_offset` | (0, 0, -0.5) | local position of `InspectPoint` (where the stalker stands) |
| `shell_visible` | true | false = the scene shows no body and has no body collider, because the furniture is already in the level: the two beds (level props, one solid box each). `hide_hall_closet` keeps its body - with a `size` 0.9 m deep it fills the niche and the wall's thickness behind its door (level_art A5.1) |

- `Shell`: the solid body (static, layer 1) - box sides and top, no floor inside. `Front`: the door
  (closet: opaque `closet_slats`; locker: `metal_locker`), animated open and shut over the kind's enter /
  exit time by `begin_enter` / `begin_exit`, with the kind's sound and noise (0.15 / 0.30 / 0.05; cue
  sheet sound.md 4.7). Under-bed: no front.
- While occupied (`finish_enter` to `finish_exit`) every mesh under `Front` is moved from render layer 1
  to layer 15 (`hidden_from_player`): the player camera does not draw it, so the view out is clear and
  the HUD overlay supplies the slats (5.8); the title camera and shadows are unaffected.
- `begin_peek`: the peek sound as an EVENT of 0.04 (under-bed: `sfx_cloth` with loudness 0.04 passed).
  `set_peek_amount` only stores the ratio: the opening is drawn by the HUD overlay.
- `tear_open()`: emits `tear_started`; export `tear_delay_s` (0.40, sound.md 7.3) later plays `sfx_tear`
  and, where set, `sfx_tear_layer` (the locker; under a bed both are empty and the spot plays nothing);
  swings `Front` to 100 degrees so that it is open at `Balance.TEAR_RIP_S`, moves `Front` back to layer 1,
  emits `torn_open`.

**Breakable** (`piggy_bank`, `HOLD` 0.8 s, prompt `smash`): `hold_begin`: `sfx_windup` (layer). On
finish: `Sfx.play_noise(sfx_smash, ...)` (1.0), swap to the static shards, `Shards.play()` (FxBurst
`bank_shards`), reveal every pickup whose `container_id` is its id, `sfx_drop` 0.45 s later at that
pickup, `Game.set_flag(bank_smashed)`.

**InspectProp** (`TAP`, prompt `look`): `Game.show_thought(thought_id)`; optional `sfx_inspect` played as
a noise event with the exported `inspect_loudness` (`window_utility`: `window_rattle`, 0.20;
`back_door_utility`: `door_locked_rattle` at pitch 0.8, 0.30).

### 5.7 Stalker (`scenes/stalker/stalker.tscn`, package `stalker`; reads brief 2.6 and 6, sound.md 3.2 and 8, level_art A6 and B3)

```
Stalker (CharacterBody3D) stalker.gd [StalkerBase]   layer 8, mask 0; group "stalker"
├─ Body (CollisionShape3D)      CapsuleShape3D r 0.35, h 2.0
├─ Visual (Node3D) stalker_visual.gd     the pivot tree of level_art B3.2 (under 450 triangles, render layer 1),
│                                        built so that its face looks along the scene's -Z
├─ Head (Marker3D)              y 1.85: sight origin, face for the death camera
├─ NavAgent (NavigationAgent3D) section 6
├─ DoorRay (RayCast3D)          from y 1.0, 1.1 m forward, mask 2
├─ Senses (Node) stalker_senses.gd
├─ Locomotion (Node) stalker_locomotion.gd
├─ Brain (Node) stalker_brain.gd
│   └─ Dormant, Breakout, Patrol, Investigate, Search, Chase, Attack, Stagger, Retreat   (Node each, one script each)
└─ Audio (Node3D) stalker_audio.gd
```

`stalker.gd` exports every number of brief 6.4-6.7; the per-menace rows of 6.5 are
`PackedFloat32Array`s indexed by menace level (index 0 unused), e.g. `patrol_speed = [0, 1.5, 1.8, 2.1]`.
Where it walks comes from level_art A6 through point ids only (3.1) and the two `StalkerBase` exports
`horseshoe_points` and `s6_waypoints`, which the level sets; the stalker package holds no coordinates.

**Senses** (signals to the Brain: `noise_heard(event, perceived, clear)`, `player_noticed(cause)`,
`saw_player_hide(spot)`).

- Hearing: on `NoiseBus.noise_emitted`, unless `is_deaf()`: `p = NoiseBus.perceived(event, global_position,
  hearing_multiplier[menace])`; if `p > 0`: `clear = p >= 0.5 or event.loudness >= 0.5`; emit. It also keeps
  `last_heard_position` for every event that passes the formula, even in `retreat` (used when a retreat
  ends at menace 3). A gunshot is an event whose `tag` equals the export `gunshot_tag` (`pistol_shot`); a
  `door_front` noise is an event whose `source` is `Level.get_by_id(&"door_front")`.
- Raw sensing, 10 Hz: the player is *sensed* when within range, within 60 deg of its facing, and a ray
  Head -> player eye (mask 3) hits nothing. Range = 14 m if `PFLAG_FLASHLIGHT_ON`, else 9 m if
  `Level.is_room_lit(Level.player_room)`, else 3.0 m standing / 1.5 m crouched. A player whose entry into a
  hiding spot has finished is never sensed; during the entry itself (movement state `hiding`, spot not yet
  occupied) the test still runs, with the torch off and the stance taken as standing (`closet`, `locker`)
  or crouched (`under_bed`). `last_sensed_time_s` records the last moment the test was true.
- Notice: skipped if the state is deaf / `chase` / `attack`. A timer accumulates while sensed and resets
  when not; threshold 0.5 s (<= 5 m) or 1.0 s, halved in `investigate` / `search`.
- Beam: flashlight on, distance <= 10 m, angle between the player's look direction and the direction to its
  chest <= 12 deg, clear ray: notice after 0.3 s whatever it faces.
- Cause on notice: `saw_light` if the flashlight is on, the room is lit or the beam rule fired; else `heard`
  if its current `investigate` / `search` was started by a noise; else `saw_close`.
- **Saw you go in** (brief 6.7), evaluated once, at `player.hiding_entered(spot)`, and never while the
  state is `dormant`, `breakout`, `stagger` or `retreat` or while it holds the S7 answer. True if any of:
  (a) `now - last_sensed_time_s <= 1.5` (the notice delay plays no part);
  (b) its horizontal distance to `spot.get_exit_position()` (the stand point) is <= 3.0 m and a ray from
  Head to the point 1.0 m above the stand point (mask 3) hits nothing - facing does not matter;
  (c) the state is `chase` and a ray Head -> player eye (mask 3) was clear at some moment of the entry.
  All three use rays against world + doors, so a wall, a closed door or the body of the spot blocks them.
  True -> emit `saw_player_hide(spot)`.
- Keeps `last_los_time_s`, `last_seen_position`, `last_heard_position` for the Brain.
- Bulbs, 4 Hz, not while `dormant` or `breakout`: every `Level.get_lights()` light that `is_on()`, not
  `is_dying()`, on its own `Level.floor_at` and with its bulb within 4 m measured horizontally (through
  walls) -> `start_dying(1.5)`.

**Locomotion** (`move_to(target: Vector3, speed: float) -> void`, `stop() -> void`, signals `arrived`,
`unreachable`, `door_shoved(door: DoorBase)`): section 6. It refuses any target on the cellar level
(`Level.floor_at == -1`) unless the Brain passes `allow_cellar`, which it does only under the S6 order, in
`investigate` of a noise, in `chase`, and in `retreat` to `retreat_point_3` (brief 6.5).

**Brain**: `change_state(id: StringName, data: Dictionary = {}) -> void`; states extend
`StalkerState` (`enter(data)`, `exit()`, `tick(delta)`, `on_noise(event, perceived, clear)`,
`on_noticed(cause)`, `on_hit() -> bool`). Transitions (numbers: brief 6.1-6.7):

| State | Does | Leaves to |
|---|---|---|
| `dormant` | stays at `nest_point`; breath loop 0.3 m above `stair_top_point` (level_art C1: behind the door, on the stairs side). On a noise >= 0.30 (cooldown 10 s), and once, forced, 0.6 s after `note_closed(note_01)`: `sfx_stir` 1.4 m below `stair_top_point`, `sfx_hasp` 0.35 s later at `door_cellar`'s `get_focus_position()` (its padlock; levels: sound.md 8.2), `Game.cue(s1_stir)` | `breakout` on `flag_changed(bank_smashed)` |
| `breakout` | timeline S2: `s2_started` (0.0), `s2_blow_1` (2.5), `s2_blow_2` (4.0), `s2_burst` (5.5, also `light_kitchen.start_dying(1.0)`), `Game.show_objective(obj_hide)` (6.0), `s2_light_burst` (6.5); at 7.0: `sfx_inhale`, `set_menace(1)`, `set_flag(stalker_released)`, `s2_emerged`. It fires the cues and plays none of the door's sounds (4.12). It never warps: during 0.0-2.3 s it travels the nav path from `nest_point` to `stair_top_point` at whatever speed that needs, with its footstep sounds off, and stands there, facing the kitchen, for the blows; from `s2_burst` on that same spot is the open doorway (the brief's "stands in the cellar doorway", level_art A6.3) and it stays on it until 7.0, playing `breakout_stand` from 6.0. **It remembers**: from `s2_started` to 7.0 it listens to `NoiseBus.noise_emitted` directly and keeps the loudest event of loudness >= 0.30 (no radius, occlusion or thunder test; events whose source is `piggy_bank` do not count; on a tie the most recent) | at 7.0: `investigate` at 2.6 m/s toward the remembered event's exact position, or - if there is none - toward `bank_point` |
| `patrol` | walks to patrol points chosen by the menace rules of 6.5: menace 1 a random ground-floor point at least 6 m of path away; menace 2 the same, every second destination being the point nearest the player's room; menace 3 the points of `horseshoe_points` in order, end to end and back, joining at the listed point nearest to it by path (never a `foyer` point; if the list is empty: a warning, and the menace-2 rule without `foyer` points). "Staying close" and the S4 breathing room as in the brief; study points only if `Level.can_stalker_reach`; never a cellar point. Pauses at each point for the menace's time, facing the marker's -Z; throat clicks | faint noise: sub-step `listen` 2.0 s facing it, a second heard noise within 6 s -> `investigate`; clear noise -> `investigate`; **a `door_front` noise that would send it to `investigate` is answered first** (below); light switched on (lure, not under a nest order) -> `investigate {lure}`; notice -> `chase`; `saw_player_hide` -> `attack {spot}` path below |
| `investigate` | walks to the target (noise position + offset up to `(1 - perceived) * 2.0` m kept inside the noise's room; quiet speed if loudness < 0.5, alert if >= 0.5, chase speed for a gunshot) | arrive -> `search` (lure: burst that bulb, `search {duration 8, inspections 0}`); a new heard noise re-targets at once (door noises too: no answer here); notice -> `chase` |
| `search` | in the room of the trail: new random room point every 3-5 s; inspects up to N hiding spots of that room, nearest first, each at most once per search (sub-step `inspect`: stand at `get_inspect_position()`, face the spot, T s). Found meter: while it inspects the player's spot, time not holding breath adds up; at 1.0 s -> kill `heard_breath`. `gasped` while it searches the player's room -> kill `heard_breath`; a gasp elsewhere is an ordinary noise and that spot is inspected first on arrival. Peek rule (6 m, clear ray to the spot, facing within 60 deg, 0.7 s of continuous peeking) -> kill `saw_hiding`. S3 changes the first such search (below) | timer -> `patrol` (first time: `Game.cue(first_search_ended)`, `show_objective(obj_study)`); noise re-targets (through `investigate`) and restarts the timer on arrival; notice -> `chase` |
| `chase` | shriek on entry; runs at the player, re-targeting 4 times a second; heard noises refresh the last known position; shoves through closed doors | within 1.2 m horizontally, on the same floor, **and** a ray Head -> player eye (mask 3) is clear -> `attack` (never through a wall or a closed door); no line of sight for 3.0 s -> go to the last known position, then `search`; hit -> `stagger`; `saw_player_hide` -> runs to the spot -> `attack {spot}` |
| `attack` | open player: the 0.6 s grab. Hidden player (`data.spot`): `spot.tear_open()` at once, the kill `Balance.TEAR_OPEN_S` (1.0 s) later | end -> `Game.kill_player(cause)`; a hit inside the 0.6 s grab -> `stagger` |
| `stagger` | 2.5 s, deaf, harmless. One exception: a house-wide `door_front` noise (a board coming free) emitted during the stagger is remembered | `retreat`; or, if a board was remembered, straight to `investigate` of the door at alert speed (no retreat, no answer) |
| `retreat` | 5.5 m/s to the retreat point farthest from the player by path (`retreat_point_3` in the cellar is allowed); stays for 25 / 20 / 15 / 10 s by hit number; harmless, hits wasted, deaf to everything below 0.85 | time up -> `patrol`, or at menace 3 `investigate` of `last_heard_position`. **Any house-wide noise (`event.house_wide`), whether it is still fleeing or already waiting, ends the retreat at once** -> `investigate` that noise at alert speed (a gunshot at chase speed), no answer |

**Hidden kills.** Every kill of a hidden player goes through `attack {spot}`: walk to the spot's stand
point if not there (at alert speed; chase speed from `chase`), then `tear_open()` and death 1.0 s later
with the recorded cause (`saw_hiding` for "saw you go in" and the peek rule, `heard_breath` for the found
meter and the gasp). `apply_hit` returns false in `dormant`, `breakout`, `stagger`, `retreat`.

**S3, the breath lesson** (once per run): it applies to the first `search` during which the player is
inside a hiding spot of the room being searched, and only to that search.
(1) The player's spot is inspected first: on entering the room it goes straight to that spot, not to the
noise position; if the search was already running when the player got in unseen, the spot is its next move.
(2) `Game.cue(s3_lesson_started)` and `Game.request_tutorial(tut_hold_breath)` fire at the moment it is in
the player's room and within 6 m of the spot (if it already is: when the search starts, or when the player
gets in) - never earlier. `Game.cue(s3_lesson_ended)` fires when that inspection ends, however it ends.
(3) The found meter needs 2.0 s for this inspection and does not fill during the 2.0 s gasp lockout.
(4) A gasp is lethal only while it is actively inspecting the player's spot. At any other moment of this
search it stops, holds `listen` toward the spot for 2.0 s and carries on; it never inspects that spot a
second time. "Saw you go in" is as fatal as ever.

**S7, the answer.** In `patrol` (walking, pausing or in `listen`), when a `door_front` noise would send
it to `investigate` - a clear one, or the second heard noise within 6 s - it stops where it is, turns to
face `door_front`, and holds the `listen` sub-step for `answer_s = 3.0` (the listen sounds of sound.md 8.1:
feet silent, one long inhale); then it investigates the door noise at the speed 6.2 gives. A faint first
door noise gets only the ordinary 2.0 s `listen`. Further door noises during the answer do not restart it
(the loudest decides the speed). There is no answer in any other state.

**S6, nest return.** The Brain listens to `Inventory.item_added(crowbar)` once and stores a pending order;
it starts when the state is `patrol`, `investigate` or `search` (otherwise at the next `patrol`):
`Game.cue(s6_started)`; in `investigate` at 2.6 m/s it walks the `s6_waypoints` in order; at the first
(the stair top), and never before 6 s after the pickup, `Game.cue(s6_stair_pause)` and 3 s without a
movement or a sound; then down the list to the last (the nest); `search` for 12 s that visits only the
points `nest_search_1..4` and no hiding spot; `Game.cue(s6_ended)`, `set_flag(nest_return_done)`; back out
along the waypoints in reverse (level_art: in and out by the north aisle), then `patrol`. Under the order
it ignores light lures; a heard noise diverts it as normal and the order then resumes from the nearest
waypoint not yet passed.

**Audio** (`stalker_audio.gd`; every group, level, pitch and interval is sound.md 3.2 and 8.1, exported).
Footsteps go by distance travelled: one step every `stride_m` of the current state - export
`strides: Dictionary` key -> metres with sound.md 3.2's values (`patrol` 0.9, `search` 0.9, `investigate`
1.0, `investigate_alert` 1.15 for `investigate` at alert speed, `chase` 1.0 - also used whenever it moves
at chase speed - and `retreat` 1.2) and `stairs_stride_m = 0.45` on the stair ramp (surface `stairs`) in every state -
plus the in-place steps sound.md lists (the one weight shift mid-`inspect`, the stumbles of `stagger`).
Each step: `SurfaceProbe` -> `Sfx.play(sfxp_footstep + surface, feet, ...)`, then signal
`step_taken(left: bool)` (the Visual plants a foot on it). Like the player it calls
`SurfaceProbe.creaky_at` every physics frame while moving and, on entering a creaky zone, lands a step at
once with its creak (`sfx_creak_board` / `sfx_creak_tread` at sound.md's pitch and level; once per
crossing; the distance counter restarts). One breath loop at a time with `play_loop_on(self)`; one-shots
with `play_on(self)`. Footsteps are off during the breakout walk; every sound is off for the 3 s of
`s6_stair_pause`. All groups have loudness 0. Ground rule 8: on `player_escaped` at once, and at
`DEATH_CUT_S` after `player_died` (after the shriek and `sfx_death_crack`), the Brain stops ticking,
Locomotion stops, every loop is stopped and nothing more is played.

**Visual** (`stalker_visual.gd`; level_art B3): limb poses are tables in the script (pivot name -> Euler
degrees per key, 10 keys per second, no interpolation); the head snaps on its own timer. The walk-type
loops (`walk`, `walk_alert`, `prowl`, `run`, `flee`) hold two plants each and are driven by the footsteps,
not by a clock: every `step_taken` from the Audio carries the loop on by half a cycle (its 4 stepped poses
spread over the time the next step is due in), so a foot plants on every footstep sound and never slides,
whatever stride sound.md sets (level_art B3.3). The Visual holds no stride numbers. Animation priority:

| Priority | Animations | Until the P1 ones exist |
|---|---|---|
| P0 | `walk` (used at every speed), `listen`, `inspect_bend`, `inspect_stand`, `attack_grab`, `stagger` | - |
| P1 | `walk_alert`, `prowl`, `run`, `flee` | `walk` |
| P1 | `breakout_stand`, `cower` | `listen` |
| P1 | `shove_door`, `tear_open` | `attack_grab` (the door timing in section 6 does not depend on the animation) |
| P1 | `sleep_curl`, `nest_paw` | `inspect_stand` |

### 5.8 HUD, touch and screens (package `ui`; reads brief 9, level_art B6, sound.md 11)

`hud.tscn` (Control, full rect, `mouse_filter = Ignore`), children in draw order: `HidingOverlay`,
`Vignette`, `Reticle`, `Prompt`, `StatusPanel`, `TextLines`, `TouchControls`. It reads only `Game`,
`Game.player` (PlayerBase), `Game.stalker` (StalkerBase), `Inventory`, `NoiseBus`, `Sfx`, `Settings`,
`Controls`. Visibility rules are brief 9.1; looks are level_art B6. Theme: `assets/ui/theme.tres` with the
engine's built-in font.

**Vignette** (`vignette.gd`, a full-rect `TextureRect` with `ui_vignette`, nearest filter): the only
vignette in the game. Opacity 25 % in play, 70 % while hiding, 85 % while hiding and holding breath
(0.3 s blends). While holding breath it beats with the heart: on every `Sfx.sound_played` whose group is
the exported `sfx_heartbeat` (`heartbeat`) it jumps to scale 1.03 and eases back to 1.00 in 0.15 s. The UI
does no bpm arithmetic of its own, so picture and sound cannot drift apart.

**HidingOverlay** (`hiding_overlay.gd`, a full-rect `TextureRect`, nearest filter, `stretch_mode =
STRETCH_KEEP_ASPECT_COVERED` - cropped on other screen shapes, never letterboxed): shown from
`hiding_entered` to `hiding_exited`, with the texture of the spot's kind (`ui_slats_closet`,
`ui_slats_locker`, `ui_underbed`; export `overlays: Dictionary` kind -> texture). Each frame it reads
`player.get_hiding_spot().get_peek_amount()` and opens the mask by that ratio the way level_art B6.6 says
(closet: a clear opening up to 28 % of the screen width on the latch side; locker: 22 %; under-bed: the
mask lifts until only the top 15 % is covered). When the spot emits `tear_started` it plays the rip of
level_art B6.6: after `rip_delay_s` (export, by kind: closet 0.4, locker 0.4, under_bed 0.65) the mask
slides off toward the hinge side (bed: lifts clear) in `rip_s = 0.15`, so it is gone when the front is
open at `Balance.TEAR_RIP_S`. It is also removed at `player_died`. P2 (level_art V4): 40 % darker while
`Game.stalker.get_inspected_spot()` is the player's closet.

**StatusPanel / Reticle / Prompt / TextLines**: as brief 9.1 and level_art B6.2. The hold ring follows
`hold_progress_changed`; the noise ring pulses on `NoiseBus.noise_emitted` when `Settings.noise_ring`.

`touch_controls.tscn`: one `Control` that handles `InputEventScreenTouch` / `InputEventScreenDrag` in
`_input` and ignores mouse events. Each finger index gets a role when it lands: a visible `TouchButton` if
inside one (circle hit test, radius = size / 2 + 12 px); else the stick if in the left zone (the left 40 %
of the canvas width and the bottom 810 px of its height: x 0-768, y 270-1080 on the reference canvas);
else look. Stick: floating base at the landing point,
`Controls.set_move(Vector2(offset.x, -offset.y) / 120)` (dragging up = forward), ZERO on release. Look:
`Controls.add_look(relative)`.

*Button touches that turn into a look (brief 9.2).* A finger that landed on a button calls
`Controls.press(action)` at once. Once it has travelled more than `look_steal_px = 40` from its landing
point it also feeds `Controls.add_look` - the first 40 px are discarded, only movement after that turns
the view. When it lifts: if the button's action is in the export `flick_cancel_actions` (default
`[interact]`), the touch had turned into a look, and it lifted less than `Balance.TAP_MAX_S` (0.3 s)
after landing -> `Controls.cancel(action)`; in every other case `Controls.release(action)`. A touch held
0.3 s or longer always keeps its button action. (Why only INTERACT: it is the one button whose action
fires on release - 5.2; the others act on press, and dragging the view while holding FIRE or CROUCH is
wanted.)

*Layout.* Every `TouchButton` has exports `action`, `size_px`, `ref_position` (its centre on the 1920 x
1080 reference, brief 9.2), `h_anchor` (`left` / `right`) and `v_anchor` (`top` / `bottom`). The brief's
centres already contain the minimum insets (72 px at the sides, 48 px at the top, 80 px at the bottom:
nothing reaches below y 1000). On the real canvas (`size` = visible rect, e.g. 2340 x 1080 on a phone,
1920 x 1440 on an iPad):

```
x = ref.x + extra_left                          if h_anchor == left
x = size.x - (1920 - ref.x) - extra_right       if h_anchor == right
y = ref.y + extra_top                           if v_anchor == top      (PAUSE, battery, objective line)
y = size.y - (1080 - ref.y)                     if v_anchor == bottom   (every other control, bottom text lines)
extra_left / extra_right = clamp(device inset in canvas px, 72, 170) - 72;  extra_top = max(device inset, 48) - 48
```

The other HUD elements use the same two anchors (left cluster to the left safe edge, right cluster to the
right safe edge - level_art B6); the reticle, prompt, hold ring and noise ring stay on the screen centre,
and the text and buttons of every screen keep their offsets from it. The bottom inset is fixed at 80 px: the home
indicator is hidden and no control sits lower. Device insets come from
`DisplayServer.get_display_safe_area()` (device pixels; divide by `window width / canvas width`) and are
read only when `OS.has_feature("mobile")` and the returned rect has an area; otherwise - desktop, headless,
an editor that reports nothing - all extras are 0. Recomputed on `size_changed`. The left zone and the
stick use the same left extra.

*Visibility.* Layout swap while `PlayerBase.is_hiding()` (PEEK, HOLD BREATH, EXIT); FIRE only with
`PFLAG_PISTOL_DRAWN`; RELOAD only with `PFLAG_PISTOL_DRAWN` and `player.get_magazine() < 4` and
`Inventory.count(ammo) > 0`; PISTOL only with `Inventory.has_item(pistol)`; INTERACT only with a target.
HOLD BREATH pulses from cue `s3_lesson_started` to `s3_lesson_ended` (never on its own timer). A hidden
button takes no touches.

`screens.tscn` (`process_mode = ALWAYS`): title, pause, options, note, death, escape panels switched by
`Game.state_changed`; a black cover (`ColorRect`, true black) shown on `title_requested` / `run_requested`
and faded out on `run_started` / when the title is up. The same cover does the hard cut at `DEATH_CUT_S`
and the `ESCAPE_FADE_S` fade - no shader is involved. Menu buttons are ordinary `Button`s calling
`Game.start_run()`, `resume()`, `go_to_title()`, `close_note()`, with the UI sounds of sound.md 11
(`sfx_tap` = `ui_tap`; `sfx_confirm` = `ui_tap` too, played at +3 dB, pitch 0.7 - there is no `ui_confirm`
group; `sfx_note_close` = `ui_note_close`). Options: look sensitivity 0.5-2.0, brightness 0.5-2.0,
volume, noise ring, vibration.

### 5.9 Effects (`FxBurst` scenes owned by `look`; looks from level_art B4 and B5.3)

Each effect is a small scene under `scenes/fx/` whose root is an `FxBurst` (3.9). A speck is a tiny
`BoxMesh` cube (2-3 internal pixels across at arm's length: 0.015 m): a cube reads as a square from every
side, so no billboard code is needed. No texture; material `flat_speck`, whose colour is the particle
colour of the effect, multiplied in by the shader (level_art B4 names the colours). The package that triggers an effect instances the
scene as a child in its own scene and calls `play()` / `play_at()`; nothing is spawned in code.

| Scene | Look | Instanced in (owner) | Played |
|---|---|---|---|
| `bulb_specks.tscn` | 6 white specks fall 0.5 s | `ceiling_bulb.tscn` (I) | on `burst` |
| `ceiling_dust.tscn` | 4-6 plaster specks drifting down 0.8 s | `cellar_door.tscn` at the door head (I); 3 pooled under `House/CeilingDust` (L, P1) | cue `s1_stir`; V1: under each of its footsteps on the ground floor while the player is in the cellar (`ceiling_dust.gd` listens to `Sfx.sound_played` for `stalker_step_*` groups) |
| `splinter_burst.tscn` | 12 pale specks thrown one way, 0.4 s | `cellar_door.tscn` (I) | cue `s2_burst` |
| `bank_shards.tscn` | 8 pink specks burst outward 0.3 s | `piggy_bank.tscn` (I) | smash |
| `board_dust.tscn` | 8 pale specks and a 0.2 s puff | `front_door.tscn`, two (I) | each freed board, at its nail ends |
| `casing_speck.tscn` | one brass speck arcing right 0.3 s | `pistol.tscn` (G) | each shot |
| `impact_specks.tscn` (P1) | 4 plaster specks (house) / 6 dark specks (stalker): the gun sets the burst's `amount` and `color` before `play_at` | `pistol.tscn` (G) | at the hit point |
| `beam_dust.tscn` (P2) | 12 slow specks, continuous, within 3 m, at 25 % strength (`flat_speck` is opaque, so the 25 % is in the speck colour, not in alpha) | `player.tscn` under the torch (P) | while the torch shines |
| `rain.tscn` (P1) | 40 `rain_streak` quads (`QuadMesh`, material `rain_streak`) falling at 9 m/s in the box beyond the porch edge, continuous | `House/Porch` (L) | shown with the porch |

Other visual beats and their single owner: head bob, screen shake, viewmodel, player glow, flashlight
looks -> player (5.1, 5.3); muzzle flash, pistol poses -> gun (5.5); light strip, bulb looks, padlock
swing, leaf jolts, split and broken cellar door, falling boards, hiding-spot doors -> interactables
(5.6); title camera drift and its glow, porch reveal, lightning flicker (P1), V1 dust (P1), V2 scratch
decals (P1: nodes shown on cue `s2_burst`) -> level (section 7); vignette, hiding overlays, death cut,
fades -> ui (5.8); stalker poses -> stalker (5.7).

---

## 6. Stalker navigation

**Decision: a navigation mesh baked at level load from the static colliders, with the stalker moved
kinematically along the path.** Reasons: the owner can move a wall or a bed in Xogot and the next run just
works (no stale baked data, no waypoints to re-link by hand on a phone); it reaches arbitrary points (noise
positions, the player, search spots) which a waypoint graph cannot; and a body that does not collide with
the world cannot get stuck on furniture.

1. `house.tscn` contains `Nav` (`NavigationRegion3D`) with an empty `NavigationMesh` sub-resource. These
   are the bake values, stated here once; other documents should point here rather than repeat them:

   | Property | Value |
   |---|---|
   | `cell_size` / `cell_height` | 0.1 / 0.1 (equal to the project's navigation defaults) |
   | `agent_radius` | 0.2. This is how far the mesh is pulled back from walls, not the creature's size (its body radius stays 0.35, brief 6.5). With 0.1 m cells a 0.9 m doorway keeps 0.5 m of mesh; pulling back by 0.35 (0.4 after rounding to cells) would leave a single 0.1 m cell in every doorway, which the bake may drop, cutting the house into pieces |
   | `agent_height` | 1.8 (it stoops through 2.05 m doors and down the stairwell; 2.0 sits exactly on the limit under a 2.05 m lintel with 0.1 m cells and can cut the mesh there) |
   | `agent_max_climb` | 0.3 |
   | `agent_max_slope` | 46 |
   | `region_min_size` | 20 (drops every island under 4 m2 of mesh: table tops, counters, beds, wardrobe tops) |
   | `geometry_parsed_geometry_type` | `PARSED_GEOMETRY_STATIC_COLLIDERS` |
   | `geometry_collision_mask` | 1 (`world` only: doors, interact colliders and areas are never baked) |
   | `geometry_source_geometry_mode` | `SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN` |
   | `geometry_source_group_name` | `navigation_mesh_source_group` (only the `Rooms` node is in this group; `Porch` is not) |

   One `NavigationRegion3D` for the whole house: ground floor, stair ramp and cellar are one connected
   mesh through the doorway of `door_cellar` (door leaves are never baked).
2. `HouseLevel._ready`: `nav.bake_navigation_mesh(false)` (synchronous, on the main thread, under the
   black cover); then `await get_tree().physics_frame` until
   `NavigationServer3D.map_get_iteration_id(map) > 0` - the map has taken the mesh in (give up after 10
   frames with `NavigationServer3D.map_force_update(map)`); only then `Level.finish_setup()`. Project
   setting `navigation/world/map_use_async_iterations = false` (section 1) keeps map updates on the
   physics frame, so the first path query after `level_ready` is valid - `Game.begin_play()` and the
   stalker's first `move_to` both come after it. If the mesh has 0 polygons: `push_error`, and Locomotion
   falls back to straight lines so the level still runs.
3. Geometry rules that keep the bake clean: the stairs are one ramp collider (visual treads have no
   collision); ceilings have no colliders at all (nothing to walk on above a room); hiding-spot bodies
   and beds are solid boxes (no interior floor); the porch is outside the source group; never scale a
   physics body - set mesh and shape sizes.
4. `NavAgent`: `radius 0.35`, `height 1.8`, `path_desired_distance 0.4`, `target_desired_distance 0.5`,
   `path_max_distance 1.5`, `avoidance_enabled false`, default post-processing.
5. Locomotion each physics frame while moving: `next = nav_agent.get_next_path_position()`; move
   `global_position` toward it by `speed * delta` including y (the path lies on the mesh, so stairs need no
   gravity); turn toward the travel direction at 360 deg/s (720 in `chase`). `move_and_slide` is not used.
   Arrival: `nav_agent.is_navigation_finished()`. Before accepting a target: project it to the floor
   (`y = Level.get_room(room).floor_y` when the room is known), snap with
   `NavigationServer3D.map_get_closest_point(map, p)`, and
   - if the snapped point is more than 0.3 m above or below that room's `floor_y` (a noise made on a table
     or shelf snapped to a leftover island; `cellar_stairs` is exempt, its floor is a ramp): snap again
     from the nearest point of the room's floor (`RoomVolume` box, at `floor_y`); still off -> `unreachable`;
   - refuse it if `not Level.can_stalker_reach(own_room, target_room)`, or if it is on the cellar level
     without `allow_cellar` (5.7) -> emit `unreachable` (the Brain then searches where it stands or picks
     another point).
   If the path ends more than 1.0 m short of the target, treat the end of the path as the destination.
6. Doors are not in the mesh; the path runs through doorways. While moving, if `DoorRay` hits a collider
   whose `Interactable.find_for` is a `DoorBase` with `blocks_sound()`: if `can_be_forced()` -> the shove,
   exactly 1.0 s (brief 6.5): t 0 stop, emit `door_shoved(door)` (the Visual starts `shove_door`); t 0.5
   `door.force_open(self)` - the blow lands, the door flies open and plays its own sounds (5.6); t 1.0
   continue. Else -> stop and emit `unreachable`.
7. Path length for decisions ("at least 6 m away", "farthest from the player", "nearest listed point"):
   `NavigationServer3D.map_get_path(map, from, to, true)` summed; at most 4 such queries per second.
   `map = get_world_3d().navigation_map`.

---

## 7. How the house scene is authored

**Decision: a one-off headless builder scene that composes modular sub-scenes and box pieces from data
tables and lets Godot save `scenes/level/house.tscn`.** The result is an ordinary scene with instanced
sub-scenes and named nodes that the owner opens and edits in Xogot; after the first hand edit the file is
the source of truth and the builder is not run again (it refuses to overwrite without `-- --force`).

- `scripts/tools/house_layout.gd` (`HouseLayout`): constants only, transcribed from level_art.md (and the
  room audio tables of sound.md): rooms (id, rectangle, floor y, ceiling height, finishes = the material ids
  of level_art B1.3, volume boxes of A1.5, reverb bus / amount / uniformity, ambience layers), wall runs
  with openings, the twelve threshold strips (A1.5), doors (A2), openings, windows and their boards (A3),
  rugs and floor patches, stairs (A1.4), props (A4: prop id, footprint, yaw), P1 deco pieces (A4, B1.4),
  interactables with their property overrides (table below), bulbs and other lights (A5.4), hazards (A5.5:
  id, type, box, active, cue), emitters (level_art C1 positions, sound.md 9.2 settings), points (A6.1,
  A6.2), the horseshoe list (A6.2), the porch and backdrops (A3). Plan coordinates are world coordinates:
  level_art's (x, z) is Godot's x / z, y is up (level_art A0).
- `scripts/tools/build_house.gd` on the root of `scenes/tools/build_house.tscn`. Run:
  `godot --headless --path P res://scenes/tools/build_house.tscn` (add `-- --force` to overwrite,
  `-- --strict` to fail on placeholders). It builds a detached tree (never added to the SceneTree, so no
  gameplay `_ready` runs), then `PackedScene.pack(root)` and `ResourceSaver.save`. Rules:
  every created node gets `owner = root`; sub-scenes are instanced with
  `scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)` and only the instance root gets an owner (so the
  file stores `instance=ExtResource(...)` plus overrides, not a copy); it sets properties only on instance
  roots, never on nodes inside an instance; materials are referenced by path; mesh and shape resources are
  sub-resources of the scene. If a sub-scene of another package does not exist yet, place a `Marker3D`
  with the same name and meta `placeholder_scene`, and report it (materials and effect scenes always
  exist: `look` is merged first). After saving it reloads the file, instantiates it, re-checks node counts
  and ids, prints a summary, frees everything and quits with 0 / 1.

Node tree of `house.tscn`:

```
House (Node3D) house_level.gd
├─ Environment (WorldEnvironment)            section 8; values from LookSettings
├─ Nav (NavigationRegion3D)                  section 6
├─ Rooms (Node3D)                            group navigation_mesh_source_group
│   └─ <room_id> (Node3D)  x 11
│       ├─ Shell (Node3D)        Floor (FloorSurface), Ceiling (mesh only), Wall_<n> (collider) with WallFace_<n>
│       │                        meshes, Lintel_<n>, Threshold_<opening id> (FloorSurface), rugs and floor
│       │                        patches (FloorSurface), window boards and night-gap quads, Trim_<n> (mesh only)
│       ├─ Props (Node3D)        instances of scenes/level/props/<prop_id>.tscn; P1 deco quads and boxes
│       ├─ Interactables (Node3D) drawers, cabinet, pickups, notes, light switch + bulb, hiding spots, bank, inspect props
│       ├─ Lights (Node3D)       non-switch lights of level_art A5.4 (furnace glow, stair slit): OmniLight3D, no shadow
│       ├─ Audio (Node3D)        SfxEmitter3D nodes, named as in sound.md 9.2
│       ├─ Volume (RoomVolume)   BoxShape3D children = level_art A1.5's boxes; never overlapping another room's (4.4)
│       └─ Points (Node3D)       patrol_<room_id>_<n> (Marker3D; -Z = the way it faces while paused)
├─ Doors (Node3D)                door_utility ... door_front (instances)
├─ Openings (Node3D)             RoomOpening x 4: the three of brief 3.2 + cellar_stairs-cellar
├─ Hazards (Node3D)              HazardZone, named by level_art A5.5's ids: 10 creaky_board, 3 creaky_tread,
│                                3 debris_patch, 1 dark_zone (two boxes)
├─ Porch (Node3D)                meshes only - no collider, no FloorSurface, not in the nav source group
│                                (level_art A3): floor, PorchLight (OmniLight3D), Backdrop; P1: roof, posts, steps,
│                                Rain (scenes/fx/rain.tscn). Render layer 13. `visible = false` until cue
│                                `front_door_started`
├─ Backdrops (Node3D)            unshaded quads behind the windows (render layer 13)
├─ CeilingDust (Node3D) ceiling_dust.gd      P1: 3 x scenes/fx/ceiling_dust.tscn (5.9)
├─ Points (Node3D)               player_spawn, title_camera (Camera3D, title_camera.gd, child TitleGlow OmniLight3D),
│                                nest_point, retreat_point_1..3, stair_top_point, bank_point, stair_foot_point,
│                                nest_route_a, nest_search_1..4, tool_wall_point
├─ Stalker (instance of scenes/stalker/stalker.tscn)
└─ Player (instance of scenes/player/player.tscn)
```

Modular pieces:

| Piece | What it is | Edited in Xogot by |
|---|---|---|
| Floor, rug, floor patch, threshold strip | `FloorSurface` (`StaticBody3D`, layer 1, with its surface id) + `Mesh` (`MeshInstance3D`, `BoxMesh`) + `Shape` (`CollisionShape3D`, `BoxShape3D`); sizes written explicitly, never scaled. Rugs, the nest slab, creaky-board patches and debris quads are flush with the floor (top at most 0.03 m above it) | moving the body; resizing = change `Mesh.mesh.size` and `Shape.shape.size` (textures re-tile by themselves, section 8) |
| Wall | One `StaticBody3D` collider of the full 0.2 m thickness, built once and parented under the first of its two rooms in `Ids.ROOMS` order, **plus two visual halves** (`WallFace` meshes, each 0.1 m thick): one under each room's `Shell`, in that room's wall material and on that room's render layer (level_art B1.3). Two finishes on one wall (bathroom, study, the kitchen band) = the half split at that height. A wall with a doorway = runs left and right + a lintel from 2.05 m to the ceiling. Outer walls have one half | as above |
| Threshold strip | The twelve of level_art A1.5 (span, top y, surface id, material, and whose `Shell` holds it), so no doorway has a hole or a surface gap. On both rooms' render layers, like the `trim_wood` reveals and trims of a doorway | - |
| Ceiling, skirting, trim, window boards, night gaps | `MeshInstance3D` only - no collider (nothing can touch them, and a ceiling collider would bake a navmesh island on top of the house) | moving / resizing the mesh |
| Stairs | One `FloorSurface` (`stairs`) with a rotated box as ramp + 12 visual tread boxes without collision + the three `creaky_tread` zones; landing = a `concrete` `FloorSurface` | - |
| Prop | `scenes/level/props/<prop_id>.tscn`, one per prop id of level_art A4 (the same scene may be placed several times): a `solid` prop has a `StaticBody3D` root (layer 1) with one or two box / cylinder shapes on its footprint, never lower than 0.35 m, and 1-4 meshes at P0 (its P1 dressing is added to the same scene later); at most 12 mesh nodes. Beds are props (the hiding spot under one is a separate `hiding_under_bed` instance with `shell_visible = false`). A prop that carries a drawer front keeps its collider 0.02 m short of that face | moving / rotating the instance |
| P1 deco | single quads and boxes put straight into the room's `Props` node from `HouseLayout`'s deco table: no scene, no collision, no script | moving the mesh |
| Interactables, doors, hiding spots, bulbs | scenes of package `interactables` (5.6) with per-instance overrides (table below) | moving the instance, changing exports |
| `RoomVolume`, `RoomOpening`, `HazardZone`, `SfxEmitter3D`, `Marker3D` points | plain nodes with foundation scripts | moving, resizing their boxes, changing exports |
| Stalker, Player | one instance each | - |

**Render layers** (section 1). The builder writes `layers` on every mesh it creates itself: floor,
ceiling, wall halves, trim and window pieces get their room's layer (`Ids.room_render_layer`); threshold
strips and doorway reveals get both rooms' layers; porch and backdrops get 13; the lights it creates get
`light_cull_mask` = own room's layer + layer 1 (porch light: section 1). Meshes inside instanced props
are not touched by the builder: at run time `HouseLevel._ready` gives every `MeshInstance3D` below
`Rooms/<room_id>/Props` that room's layer - so a prop the owner drops into a room in Xogot is lit correctly
without knowing about layers. Scenes of `interactables` keep layer 1 (a `CeilingBulb` moves its own fixture
meshes to its room's layer, 5.6).

**Materials.** The builder only assigns materials by id from level_art B1.3
(`res://assets/materials/<material_id>.tres`): the finishes table gives each room's wall, floor and
ceiling material, the prop rows give the rest. Tint and grime range are stored in each material file (section 8), so the builder creates
no materials and sets no shader parameters.

**Per-instance overrides the builder writes** (data source in brackets):

| Scene | Properties set per instance |
|---|---|
| every interactable | `instance_id`, `room_id`, position, yaw |
| `door.tscn` (level_art A2, sound.md 4.1) | `room_a`, `room_b`, `initial_state`, `required_key`, `hinge_side`, `swing_side`, `creak_pitch`, `leaf_material` (`door_study`), `strip_light_id = light_hallway` and `strip_side` (`door_child_bedroom`) |
| `cellar_door.tscn` (A2) | `room_a = kitchen`, `room_b = cellar_stairs`, `hinge_side`, `dip_light_id = light_kitchen` |
| `front_door.tscn` (A2, A3) | `room_a = foyer`, `room_b = &""`, `hinge_side`, `swing_side = room_a`, `open_angle = 80`, `exit_trigger_offset`, `exit_trigger_size`, `board_rest_points` |
| `drawer.tscn`, `cabinet.tscn` (A4) | `front_size` |
| `pickup_*.tscn`, `note.tscn` (A5.2, A5.3) | `item_id`, `amount`, `container_id` (the storage, or `piggy_bank` for `key_study`); position = level_art's absolute position |
| `light_switch.tscn` (A5.4) | `initial_state`, `bulb_path` |
| `ceiling_bulb.tscn` (A5.4) | `room_id`, `light_range`, `light_energy`, `light_color`, `fixture`, `flutter` (`light_bathroom`) |
| `hiding_*.tscn` (A5.1 placement table) | origin = front-face centre, yaw, `kind`, `size`, `view_anchor_offset` (the listed depth behind the front, at the kind's eye height), `exit_offset` and `inspect_offset` (both the stand point: 0.5 m in front, beds 0.45 m), `shell_visible` (false for `hide_child_bed` and `hide_master_bed`; `hide_hall_closet` gets `size` 1.0 x 2.05 x 0.9) |
| `inspect_*.tscn` (A3) | `thought_id`, `inspect_loudness` |
| `SfxEmitter3D` (16 nodes: name and settings from sound.md 9.2, position from level_art C1, which puts every one inside its own room's volume) | name `emit_*`, `sfx_group`, `mode`, `interval_min_s`, `interval_max_s`, `volume_db`, `stop_on_cue = s2_started`, `resume_on_cue = s2_emerged`, `stop_fade_s = 0.3`, `resume_fade_s = 4.0`; `end_on_cue = front_door_opened` on `emit_foyer_door_wind` only |
| `RoomVolume` (A1.5; sound.md 2.2, 9.1) | `room_id`, `floor_y`, boxes, reverb properties, `ambience_layers` |
| `HazardZone` (A5.5) | `instance_id`, `zone_type`, box, `active`, `activate_on_cue` (`debris_kitchen`: inactive, `s2_burst`), `visual_path` |
| Stalker (A6.2, A6.3) | `horseshoe_points = [patrol_hallway_2, patrol_kitchen_1, patrol_living_room_2]`; `s6_waypoints` keeps its default (3.9), which is level_art's route |

`HouseLevel` (`house_level.gd`; exports `debug_start: StringName = &"start"`, `prop_cull_m: float = 0.0`):

- `_ready`: fills the `Environment` from `LookSettings` (section 8) with ambient energy x
  `Settings.brightness` (again on `Settings.changed`); gives prop meshes their room's render layer (above)
  and, if `prop_cull_m > 0`, that `visibility_range_end` (level_art B2.2 allows 24 m; off by default
  because the far plane already cuts at 30 m); registers the `Points` children with
  `Level.register_point`; bakes the navmesh and waits for the map (section 6); picks the mode; calls
  `Level.finish_setup()`.
- Title mode (`Game.state == title`): `Level.set_tracked(title_camera)`, the title camera is current, the
  player node is hidden and not processing. `title_camera.gd` (level_art A3): FOV 55; the eye glides 0.4 m
  straight toward `door_front` over 24 s with a sine ease and back over the next 24 s, for ever, always
  aimed at the look target; no cut. Its `TitleGlow` (exports `glow_energy = 0.5`, `glow_range = 4.5`,
  attenuation 1.5, colour `look.glow_color`, no shadow, all layers) is on only in this mode, its energy x
  `Settings.brightness`. Play mode: the player is tracked, its camera is current, `TitleGlow` is off.
- Porch: on cue `front_door_started` -> `Porch.visible = true`.
- P1: V2 scratch decals (hidden nodes under `kitchen/Props`) are shown on cue `s2_burst`;
  `lightning_flash.gd` recolours the `flat_night` and `backdrop_yard` materials on `thunder_incoming`
  (level_art A3; it restores them afterwards, and on `_exit_tree`, because the materials are shared files).
- Direct-run mode: if the house is the tree's current scene (the owner pressed "play scene" in Xogot) it
  adds `Main.HUD_SCENE` on a `CanvasLayer` if the file exists, calls `Game.start_run()` +
  `Game.begin_play()`, and then applies `debug_start`. (The picture is then full-resolution and undithered
  - `Main` is not there - but the shader globals keep their project-setting defaults, so the wobble is
  right.)

  | `debug_start` | State it sets up (through `Game`, `Inventory` and the foundation contracts only; pickups it hands out are freed from the world) |
  |---|---|
  | `start` (default) | nothing: the level as it begins |
  | `after_breakout` | `bank_smashed`, `stalker_released`, menace 1; `door_cellar.break_open()`; `light_kitchen` and `light_hallway` burst; `debris_kitchen` active; `key_study` in the inventory; player at `bank_point`; stalker in `patrol` at `patrol_kitchen_1` |
  | `armed` | `after_breakout` plus: `door_study` unlocked (`closed`, flag `study_unlocked`), `pistol`, 2 `ammo` and `key_front_door` in the inventory (menace 2); player at `patrol_study_1` |
  | `finale` | `armed` plus: `crowbar`, flag `nest_return_done`; player in the foyer 1.5 m from `door_front`, facing it; stalker in `patrol` at the first horseshoe point |

  `debug_start` is ignored when the house is loaded by `Main`, so it can never leak into the real game.

---

## 8. Retro rendering (how; the look and its values are level_art.md's)

Everything in this section except the `Environment` and the lights is built by package `look`, which is
merged before the seven parallel packages start, so every shader, material, texture and effect path
exists from their first commit. Values come from `LookSettings` (3.12), whose defaults are level_art B2.2.

| Feature | Implementation |
|---|---|
| Low internal resolution, hard square pixels | `Main` sizes `WorldViewport` to about `target_rows` (360) rows and scales `WorldView` up by a whole number of device pixels with nearest filtering (3.10). `stretch_shrink` and viewport 3D scaling are not used. The UI stays at full resolution |
| Colour depth + dither | `post_retro.gdshader` (`canvas_item`), the material of `WorldView`: sample the viewport texture, take the internal pixel coordinate from `UV / TEXTURE_PIXEL_SIZE`, add a fixed 4 x 4 Bayer threshold scaled to one colour step x `dither_strength`, quantise each channel to `color_levels` (32) steps. Two uniforms, nothing else - no brightness, vignette or fade (3.2, 5.8) |
| Vertex snapping (wobble) | In `vertex()`: compute the clip-space position, divide by w, round x / y to a grid of `rows` cells down the screen and `rows x VIEWPORT_SIZE.x / VIEWPORT_SIZE.y` across (square cells on any aspect), multiply back, write `POSITION`. `rows` = the material's `snap_rows` if > 0, else the global `psx_snap_rows` (180). Skip the snap when w <= 0; guard against a zero `VIEWPORT_SIZE`. `VERTEX` itself is left alone, so lighting and fog use the true position |
| Affine texture warp | Blend between perspective-correct UV and UV interpolated without perspective (`UV * w` and `w` as varyings) by the global `psx_affine_amount` (0.0; at most 0.25) |
| Textures | Nearest filter, repeat on, no mipmaps (sampler hints `filter_nearest, repeat_enable`; the importer default of section 1 does the rest). A material without a texture samples white (`hint_default_white`), so the flat-colour materials are the same shader with only a tint |
| UV modes | `uv_mode` 0 `mesh`: the mesh's own UVs (quads, cylinders). 1 `world`: UV = world position projected along the face's dominant normal axis x `tiles_per_metre` (level_art: 32 px per metre = 0.5 for a 64 px texture, 1.0 for a 32 px one; doubled where its table says 64 px/m) - any box of any size tiles correctly, also after the owner resizes it. 2 `box`: `fract(UV x (3, 2))` computed per pixel, which stretches the texture once over each face of a `BoxMesh` (whose own UVs are a 3 x 2 sheet). level_art's `mesh` flag means mode 2 on boxes and mode 0 on everything else |
| Atlas cells | `instance uniform vec4 uv_rect` (offset x, y, scale x, y; default the whole texture), applied after the UV mode. A mesh shows one cell of `pickup_atlas`, `label_tins`, `picture_frames`, `decal_atlas`, `viewmodel_atlas` or one frame of `door_cellar` by setting this one per-mesh parameter in its scene (`instance_shader_parameters/uv_rect`); it is the only instance parameter in the game |
| Tint and particle colour | `uniform vec4 tint` x texture x vertex `COLOR` (an `FxBurst` sets its speck colour as the particle colour) |
| Wall grime | `grime_amount` (0 = off; 0.35 on materials flagged `grime`) darkens toward both ends of `grime_range` (storey floor y, ceiling y: (0, 2.6), or (-2.6, -0.4) for `wall_brick`): full strength at the ends, fading out over the bottom 0.4 m and the top 0.3 m, by world height |
| Hard cut-out | `alpha_cut` (0 = off; 0.5 on materials flagged `scissor`): `discard` below it. `ALPHA` is not written, so cut-out materials stay in the opaque pass with depth |
| Minimum light | `min_light` (0; 0.06 on `view` materials) adds that fraction of the surface colour as emission, so the hands never vanish |
| Lighting | Lit variants: `diffuse_lambert, specular_disabled`, per pixel (the flashlight cone shows on large unsubdivided boxes). Unlit variants: `unshaded`. No normal, roughness or AO maps |
| Fog | Never `fog_disabled`: the environment's fog reaches these shaders automatically |

**Shader files.** `psx_common.gdshaderinc` holds everything above. Each `.gdshader` is a few lines:
`shader_type spatial;`, its `render_mode`, optional `#define`s read by the include (`PSX_UNLIT`,
`PSX_BLEND`), then `#include "psx_common.gdshaderinc"`. The blended variants write `ALPHA` = texture
alpha x tint alpha x `COLOR.a`.

| File | `render_mode` | For level_art flags |
|---|---|---|
| `psx_lit` | `diffuse_lambert, specular_disabled` | none, `grime`, `scissor`, `view` |
| `psx_lit_double` | + `cull_disabled` | `double` (with or without `scissor`) |
| `psx_lit_blend` | + `cull_disabled`, `blend_mix` | `blend` (`window_glass`) |
| `psx_unlit` | `unshaded` | `unlit` (with or without `scissor`, `view`) |
| `psx_unlit_blend` | `unshaded, cull_disabled, blend_mix` | `unlit` + `blend` (`rain_streak`, `flat_light_strip`, `flat_spill`) |
| `psx_unlit_add` | `unshaded, cull_disabled, blend_add` | `add` (`muzzle_flash`) |

**Material library.** One `ShaderMaterial` file per row of level_art B1.3, named by its material id:
`assets/materials/<material_id>.tres` (85). Each holds: the shader chosen by the table above, the texture
(or none), `tint`, `uv_mode` and `tiles_per_metre`, and - by flag - `grime_amount` / `grime_range`,
`alpha_cut`, `snap_rows = 360` and `min_light = 0.06` (`view`). No material is created anywhere else, and
no script edits a shared material at run time except the lightning (section 7). Only the materials
level_art flags `blend` or `add` are transparent; if a blended material misbehaves on the phone, level_art
B1.3 allows drawing it opaque.

**Textures.** `scenes/tools/build_textures.tscn` (`build_textures.gd`, GDScript on Godot's `Image` class;
run headless like the house builder) writes every PNG of level_art B1.2 (55 world textures into
`assets/textures/`) and B6.7 (18 icons into `assets/ui/icons/`; `ui_vignette`, the three hiding masks and
`ui_paper` into `assets/ui/overlays/`) from the recipes in those tables. Rules: one function per texture;
a `RandomNumberGenerator` seeded from the texture's name, so the output is identical on every run and one
texture can change without touching the others; exact sizes from the tables; the final palette snap of
the recipe. A texture whose recipe is not written yet is still produced - its base colour plus value
noise - so **all 78 files and all 85 materials exist from the first commit of `look`** and nobody waits
for art. The PNGs and the `.import` files Godot generates for them are committed; the game never runs the
generator. `flashlight_cookie` (P1) is assigned by the player package as the flashlight's `light_projector`.

**Environment** (`House/Environment`, filled by `HouseLevel` from `LookSettings`): `background_mode =
BG_COLOR` with `background_color`; `ambient_light_source = AMBIENT_SOURCE_COLOR`, `ambient_light_color`,
`ambient_light_energy` = `ambient_energy` x `Settings.brightness`, `ambient_light_sky_contribution = 0`;
`reflected_light_source = REFLECTION_SOURCE_DISABLED`; `tonemap_mode = TONE_MAPPER_LINEAR`, exposure 1.0;
`fog_enabled = true`, `fog_mode = FOG_MODE_EXPONENTIAL`, `fog_density`, `fog_light_color` = the background
colour, `fog_light_energy = 1.0`, `fog_sun_scatter = 0`, `fog_sky_affect = 1.0`,
`fog_aerial_perspective = 0`. If `fog_use_depth` is set (level_art B2.2's fallback, for a phone on which
exponential fog looks wrong): `fog_mode = FOG_MODE_DEPTH`, `fog_depth_begin = 0`, `fog_depth_end =
fog_depth_end_m` (30), `fog_depth_curve = 1.0`. Glow, SSAO, SSR, SDFGI, volumetric fog and adjustments off.

**Camera and lights.** Player camera: FOV 68, near 0.05, far `camera_far` (30 m) - the far plane is the
cull distance; `HouseLevel.prop_cull_m` can add a per-prop cut (section 7). Lights: `OmniLight3D` for
bulbs, furnace glow, stair slit, porch light, player glow, title glow, hand fill and muzzle flash, all
without shadows; one `SpotLight3D` flashlight with `shadow_enabled` - the only shadow caster, alone in a
512 px quadrant of the 1024 atlas (section 1, 3.10). Every light's `light_cull_mask` follows the table in
section 1; with it no mesh is reached by more than 4 lights (the Mobile renderer's limit is 8 omni + 8
spot per mesh). No `DirectionalLight3D`.

**What cannot be seen headless.** Godot 4.4 has no shadow-pass flag in spatial shaders, so the vertex snap
also runs when the flashlight's shadow map is drawn: shadow edges shimmer by about a centimetre as the
beam moves, which is in style. If the phone shows striped self-shadowing, raise the flashlight's
`shadow_bias` export (0.05, up to 0.15) before touching the shader.

**Shader checks.** Required, headless (`test_look`): every `.gdshader` and every material is loaded and
put on a visible mesh for a frame; any `SHADER ERROR` line fails the run (ground rule 7). Optional, where
a software GL exists:

```
xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path P res://scenes/test/test_look.tscn
```

This checks only that the shaders translate to GLSL; it runs the Compatibility renderer, which may reject
the `instance uniform`, so its result never fails the package. The `mobile` renderer and the picture
itself are checked on the owner's first run in Xogot; keep the shaders short and conservative.

---

## 9. Performance budget (iPhone 12 or newer: 60 fps; never below 30)

| Item | Budget |
|---|---|
| 3D resolution | about 360 rows (`LookSettings.target_rows`; 270 and 216 are the fallbacks for a slow phone) |
| Draw calls in view | <= 250 |
| Triangles (level_art B1.3) | whole level < 25 000; < 12 000 in any view; stalker < 450; viewmodels < 350 together |
| Mesh nodes in the house | <= 600 `MeshInstance3D` at P0 (walls are two visual halves); P1 deco may add up to 150 |
| Lights | 15 light nodes in all (level_art A5.4: 11 in the level, 4 on the player); <= 4 reach any one mesh; exactly 1 shadow caster (flashlight), atlas 1024 with one 512 px slot, hard filter; no `DirectionalLight3D` |
| Textures | 55 world textures, none over 128 px on a side; 23 UI textures (18 icons of 64 px, `ui_paper` 96 px, four 320 x 180 overlays); <= 80 files, about 1.8 MB uncompressed in memory (budget 4 MB); no mipmaps |
| Materials / shaders | 85 material files on 6 small surface shaders + 1 post shader; no screen-texture or depth-texture reads; transparency only on the materials level_art flags `blend` / `add` (window glass, rain, light strip, light spill, muzzle flash) |
| Particles | `CPUParticles3D` only, <= 40 specks alive at once (rain, P1, aside) |
| Physics | 60 Hz; 2 kinematic bodies; <= 60 areas; <= 14 raycasts / point queries per frame on average (sight 10 Hz, targeting 15 Hz, surface and hazard probes) |
| Navigation | bake <= 500 ms at load; <= 4 path queries per second |
| Audio | 32 one-shot voices (16 + 12 + 4) + 22 loops (10 + 12); bus count and effects as sound.md 1 defines; <= 3 reverb buses; 44.1 kHz; one-shots mono WAV, loops OGG; audio memory <= 60 MB |
| Script time | < 2 ms per frame; no allocations in per-frame loops (reuse query objects and arrays) |
| Memory / loading | < 300 MB total; boot to title < 5 s; run (re)start < 1.5 s |

If the frame rate is short on the owner's phone, in this order: `target_rows` 270; flashlight cookie off
(level_art B2.5); `prop_cull_m = 24`; P1 deco off.

---

## 10. Work packages

Build order: `foundation` is built and merged first; then `look` (10.9); then the other seven at the same
time. The sub-sections keep their v1 numbers (10.2-10.7; 10.8 is now `ui`, 10.9 the new `look`) so that
references to a test by number in the other documents stay valid. A package edits only its own files
(section 2). Its tests use foundation base classes as stand-ins for
other packages (`PlayerBase.new()`, `StalkerBase.new()`, `DoorBase.new()`...), and files of `look` by path.
Every package must also pass: the `--import` run with a clean `git status` afterwards, `gdformat --check`,
`gdlint`, and its test scene with exit code 0 and none of the failure strings of 3.11. Test scenes double
as phone sandboxes when not headless (3.11). "Reads" lists the spec sections a package's coder must have
open besides this file.

### 10.1 `foundation`

- **Owns**: everything tagged F in section 2, and the one added line in the repo's `gdlintrc`.
- **Provides**: the project, settings and layers of section 1; `default_bus_layout.tres` built from
  sound.md section 1; all seven autoloads fully working; every class of 3.1, 3.9 and 3.12 with working
  defaults, including `SfxEmitter3D`, `FxBurst` and `LookSettings` with `assets/look/look.tres`; `Main`;
  `TestCase`; `assets/audio/sfx_manifest.json` copied from the spec folder (or `{"version":1,"clips":[]}`
  if absent); the folder skeleton.
- **Reads**: brief (ids, texts, shared numbers), sound.md 1 (bus table), level_art B2.2 (look defaults).
- **Acceptance** (`test_foundation.tscn`):
  1. `--import` exits 0 and `git status` is clean after it; `godot --headless --path P --quit-after 120`
     boots `main.tscn` with no failure string (missing HUD, level or post material are warnings).
  2. Every autoload exists and has every function and signal listed in section 3 (`has_method`, `has_signal`).
  3. `Ids` arrays have the sizes of brief 4 (11 rooms, 6 surfaces, 11 interactable types, 9 stalker states,
     6 game states, 5 death causes, 8 doors, 10 storages, 7 lights, 7 hiding spots); `ROOMS` is in the
     order of 3.1; `room_render_layer(utility_room) == 2`, `(cellar) == 12`, unknown id -> 1;
     `render_bit(14) == 8192`.
  4. Game flow: title -> `start_run` + `begin_play` -> `playing`; `open_note(note_02)` -> `reading`, tree
     paused, `close_note` -> `playing` and objective `obj_chain`; `pause` / `resume`; `kill_player(heard)` ->
     `dead` + `player_died`; `start_run` again resets flags, inventory, clock; `escape` -> `escaped`.
  5. Menace: adding `crowbar` raises it to 2 and shows `obj_need_key`; `boards_left = 2` raises it to 3; it
     never drops.
  6. Inventory: fourth battery refused (`add_item` returns 0 at 3 spares); `reset` leaves only `flashlight`.
  7. Noise formula, two `RoomVolume`s in the scene: loudness 0.30 same room -> radius 9.0; perceived 0.5 at
     4.5 m; other room -> 7.2; other floor -> 4.5; `mask 0.5` halves it; loudness 0.85 -> perceived 1.0 at
     50 m; loudness 0 emits nothing; no event outside state `playing`.
  8. Sfx with no backend: a registered group of 3 clips -> 30 picks never repeat back to back; `play_noise`
     emits `sound_played` and a noise event with the clip's loudness; explicit loudness wins; unknown group
     returns -1. A clip marked `missing` is never picked; a group whose clips are all missing plays its
     fallback group when `SfxBackend.get_fallback_groups()` names one, and otherwise still emits the
     noise event (and `sound_played` with a null clip) and returns -1; `is_playable` reports both cases.
  9. Level: `room_at`, `floor_at`, adjacency, `can_stalker_reach` false through a `locked` `DoorBase` and
     true once `closed`; `get_acoustic` returns all four classes in a 3-room fixture; a point on the face
     shared by two touching volumes belongs to the room earlier in `ROOMS`; `player_room` keeps its last
     value while the tracked node is in no room.
  10. `SurfaceProbe.probe` returns `tile` on a tile `FloorSurface` and `debris` inside an active
      `debris_patch`; `creaky_at` returns the zone inside an active `creaky_board`, null outside it and
      null when the zone is inactive; `Interactable.find_for` resolves a nested collider.
  11. `Controls`: dead zone (0.1 -> ZERO, 0.5 -> unit vector); press / release signals with held time;
      `cancel` emits `action_cancelled` and no `action_released`; the disabled state blocks everything but
      `pause`.
  12. Every bus of sound.md section 1 exists in `AudioServer`, in its order, and every bus named by a
      manifest clip exists.
  13. `Main` sizing: with the window at 1920 x 1080 `get_pixel_scale() == 3` and `WorldViewport.size ==
      (640, 360)`; at 2532 x 1170 -> 3 and (844, 390); at 2360 x 1640 -> 5 and (472, 328); the two shader
      globals hold the `LookSettings` values.
  14. `LookSettings.get_default()` returns the level_art B2.2 defaults (rows 360, snap 180, affine 0,
      levels 32, fog 0.045, ambient 0.10) also when `look.tres` is deleted.
  15. `SfxEmitter3D` with a registered test group: `start` / `stop` / `is_running`; it stops on its
      `stop_on_cue` and resumes on its `resume_on_cue`; it stays silent after `player_escaped`.
      `FxBurst.play_at(p)` moves the node to `p` and sets `emitting`.
  16. Headless, the test's canvas is 1920 x 1080 (3.11) and the watchdog counts frames.
  17. The repo `gdlintrc` contains `max-public-methods: 40`.

### 10.2 `audio_runtime`

- **Owns**: files tagged A.
- **Provides**: `scenes/audio/audio_runtime.tscn` (root extends `SfxBackend`) implementing 4.3-4.10; the
  audit tool.
- **Reads**: sound.md (all of it) and the manifest - names and values.
- **Acceptance** (`test_audio_runtime.tscn`; clips are registered with `Sfx.register_clip` using tiny
  generated `AudioStreamWAV`s, so no audio files are needed):
  1. `Sfx.has_backend()`; a 3D one-shot returns a handle > 0 and `is_playing` is true on the next frame.
  2. 60 one-shots in one frame never use more than the 16 + 12 pooled players; no node is created. With
     `Shots2D` full of 0.3 s clips and one 4 s clip, the next 2D shot steals a short one: the long clip
     is still playing.
  3. Every 3D pool player has `area_mask == 32`; `max_distance` follows the clip.
  4. `play_loop` + `set_volume` + `stop(handle, 0.2)`: playing, then silent and released within 0.4 s.
  5. `play_on(target)` follows the target; freeing the target stops the voice.
  6. Occlusion fixture (3 `RoomVolume`s, one `DoorBase`, tracked listener): source behind the closed door
     -> voice bus is the wall bus; after `set_state(open)` it is `clip.bus` within 0.3 s; source on the
     other floor -> floor bus; in twin mode (`wall_bus` / `floor_bus` empty) `B.wall` and `B.floor` exist
     for every 3D bus `B` in use and send to `B`.
  7. Ambience: moving the tracked node between two rooms leaves exactly the new room's layer groups
     playing after `ambience_fade_s`, each on its own clip's bus (the rain layer on `rain_bus`); with the
     tracked node in no room the last room's layers keep playing.
  8. Pause rule: in `reading` the room layers are still audible (not `stream_paused`); in `paused` they
     are `stream_paused` and resume afterwards; a clip on `UI` plays in both; a world one-shot reports
     `stream_paused` in both.
  9. Tension: a registered `StalkerBase` going `patrol` -> `search` -> `chase` -> `patrol` gives the layer
     targets of the `layer_targets` export for each state; sub-step `inspect` at the player's own spot
     forces them silent; the `sfx_sting` hook fires on the transitions sound.md 10 lists.
  10. Heartbeat: plays on its clip's bus (`Body`), never on the tension bus; interval 0.86 s at 12 m and
      0.43 s at 1 m (+/- 0.05).
  11. Hiding muffle: a `PlayerBase` emitting `hiding_entered` with a spot of each kind moves the world
      low-pass to `hidden_cutoff_hz[kind]` within `muffle_fade_s`; `hiding_exited` returns it to 20 000 Hz
      or more.
  12. Ducks: for every row of the `ducks` export (D1-D6), its trigger lowers its bus by its depth within
      its attack time and its release restores it (the test walks the table, so it also covers a changed table).
  13. Rain states: the `front_door_opened` and `escaped` rows of `rain_states` move the `rain_bus` filter
      and gain to their values; `run_requested` resets them.
  14. End-state gate: after `player_escaped`, and from `DEATH_CUT_S` after `player_died`, a clip on
      `Footsteps` is refused (handle -1, no voice) while clips on the `end_state_buses` play; all ducks
      are released and the tension layers are at silence on escape; the gate opens on `run_requested`.
      Death: every world voice is stopped at the cut, then `DEATH_SILENCE_S` of silence, then the death drone.
  15. Fallbacks: a group whose clips are all missing plays its `fallback_groups` row with that row's
      volume and pitch.
  16. P1 thunder: none in title or during S2; `thunder_incoming` comes 0.3 s before the roll; the
      `NoiseBus` mask is 0.5 for `THUNDER_ROLL_S`.
  17. `audit_sfx.tscn` exits 0 in non-strict mode; given a scene with an `sfx_` hook naming an unknown
      group it reports that hook; it also walks the Dictionary and Array exports (`tension_groups`,
      `ambience_layers`, `fallback_groups`, `ducks`) and reports a group with neither clips nor fallback.

### 10.3 `player`

- **Owns**: files tagged P.
- **Provides**: `scenes/player/player.tscn` (root extends `PlayerBase`) per 5.1-5.4, with the glow, the
  torch-hand viewmodel and an empty `WeaponMount`.
- **Reads**: brief 5 and 7; sound.md 3.1, 6, 7; level_art B2.4 (glow), B2.5 (flashlight), B4 (bob, shakes,
  death camera), B5.2 (torch hand).
- **Acceptance** (`test_player.tscn`: a 12 x 12 m wood `FloorSurface`, a tile strip, one `creaky_board`
  zone 0.6 m wide, a wall; driven through `Controls`):
  1. Walk 2.0 s forward: distance 4.4 m +/- 0.3; footstep noises tagged with the wood group, loudness 0.16
     +/- 0.005, count 4 +/- 1.
  2. Crouch: eye height 0.95 after 0.3 s, speed 1.1, step loudness 0.048; cannot stand under a 1.3 m ceiling.
  3. Sprint: speed 4.6, step loudness 0.384, stamina empty after 5.0 s +/- 0.2, then no sprint for 4 s and
     exactly 4 noises of 0.20.
  4. Tile strip gives the tile group and 0.18. Creaky zone: 20 walking passes straight across it from
     random start offsets give exactly 20 creak noises of 0.30, each in the same frame as a footstep;
     crouched passes give 0.08; standing still inside gives none; leaving and re-entering creaks again.
  5. Look: 100 px of drag at sensitivity 1.0 turns 18 degrees; pitch clamps at +/-75.
  6. Flashlight: a tap emits 0.04 and flips `PFLAG_FLASHLIGHT_ON`; with charge forced to 5 s it dies after
     5 s; hold 0.5 s with a spare -> 2.0 s later charge ratio 1.0 and one battery fewer. Light node:
     `spot_range` 16, `spot_angle` 24, colour and energy from `LookSettings`, the only light in the scene
     with `shadow_enabled`.
  7. Dark zone: `set_in_dark_zone(true)` with the light on turns it off within 0.7 s and `false` relights
     it; entered with the light off it stays off on leaving; pressing the button inside changes neither
     outcome.
  8. Stalker near: with a `StalkerBase` 5 m away on the same floor the light energy moves between 45 % and
     95 % and at least 3 `flashlight_buzz` plays arrive in 3 s (`Sfx.sound_played`); none with it 5 m away
     horizontally on the other floor, none at 9 m.
  9. Interaction with three test `Interactable`s 1.5 m ahead: nothing happens on the press; `TAP` fires on
     `action_released` and not on `action_cancelled`; `QUICK_SLOW` gives `quick` on a release at 0.1 s and
     `slow` at 0.3 s of hold; a `HOLD` of 0.8 s begins at 0.3 s, finishes 0.8 s after the press, sets
     `PFLAG_BUSY` and blocks movement; releasing at 0.5 s cancels it; a cancel at 0.2 s does nothing. A
     target behind the wall or 2.5 m away is never acquired.
  10. Hiding with a `HidingSpotBase` of each kind: state `hiding` after the kind's enter time; body
      collision off; look clamped to the kind's yaw; `exit_hide` restores state and collision; after the
      spot emits `tear_started` the exit and peek actions do nothing; the glow energy is halved inside.
  11. Breath: holding 7.0 s -> `gasped` + noise 0.35, then 2.0 s lockout; refill to full in 4.0 s; at least
      3 `breath_fear` plays in 8 s of hiding without holding, none while holding.
  12. Glow: `Head/Glow` energy = `look.glow_energy` x `Settings.brightness` (setting brightness 2.0
      doubles it). Every mesh under `Viewmodel` has `layers == Ids.render_bit(14)`; `HandFill` has cull
      mask layer 14 only; the camera's `cull_mask` excludes layer 15.
  13. Shake and bob: `add_shake(0.4, 0.15)` rolls the head and is back at 0 after 0.15 s; each of the cues
      `s2_blow_1`, `s2_blow_2`, `s2_burst` produces one; the camera dips 0.02 m on a walking step.
  14. End states: `Game.kill_player` -> movement state `dead`, no response to `Controls`, the camera faces
      the stalker's head within 0.3 s; from `DEATH_CUT_S` on, and after `escape`, 2 s of stick input
      produce no `Sfx.sound_played` from the player.

### 10.4 `interactables`

- **Owns**: files tagged I.
- **Provides**: the scenes of 5.6 with the stated origins, children and exports.
- **Reads**: brief 2, 5.2, 6.3, 7; sound.md 4; level_art A2 (doors), A3 (window, back door, exit), A4
  (drawer fronts), A5 (hiding spots, pickups, notes, lights), B4 (effects), B6.6 (what the hidden view needs).
- **Acceptance** (`test_interactables.tscn`, actor = a plain `PlayerBase`; timings +/- 0.1 s; noise checked
  through `NoiseBus.noise_emitted`):
  1. Door: quick open 0.35 s / 0.45; slow open 1.8 s / 0.10; quick close 0.55; slow close 0.10; leaf layer is
     2 when closed and 16 when open; `force_open` opens with no noise event.
  2. Door swing: with `hinge_side` and `swing_side` set, the open leaf ends on the `swing_side` whether
     the actor stands on the `room_a` or the `room_b` side, and for `force_open` from either side;
     `creak_pitch = 0.88` reaches the creak's `sound_played` pitch; `leaf_material` is applied.
  3. Light strip: with `strip_light_id` naming a test `LightBase`, the strip is visible while that light
     is on, hidden when off and hidden for good after `burst`.
  4. Locked door: 0.30 + `think_study_locked`; with `key_study` in `Inventory`: 1.0 s, 0.15, state `closed`,
     flag `study_unlocked`.
  5. Cellar door: tried by hand 0.30 + `think_cellar_padlock`; cue `s1_stir` swings the padlock, plays the
     dust and calls `dip` on the `dip_light_id` light, with no sound of its own; `s2_blow_1` and
     `s2_blow_2` each play `sfx_blow` once (`Sfx.sound_played`); `s2_burst` plays `sfx_burst`, state
     `broken`, `is_passable()`, splinters played.
  6. Drawer and cabinet: quick 0.25 s / 0.30, slow 1.2 s / 0.06; `front_size` sizes mesh and collider. A
     pickup with the storage's `container_id` is not targetable while it is closed; open, the storage's
     prompt is `take` and a tap takes the item; with three spare batteries a battery gives `carry_full`
     and stays; once empty the prompt is `close`.
  7. Pickups: battery / ammo / pistol 0.03, key 0.06, crowbar 0.25; `Inventory` counts change; the fourth
     battery stays in the world.
  8. Note: noise 0.03, state `reading` and `note_opened` with the brief's text; after `close_note` the
     note is gone.
  9. Light: switch -> `on`, `Level.is_room_lit` true, noise 0.05; `start_dying(1.5)` -> `burst` after 1.5 s
     with the speck effect played; a burst light cannot be switched on but its switch still clicks (0.05);
     `Level.light_state_changed` fired each time; `dip(0.8, 0.15)` and `get_brightness()` behave as in
     3.9; with `room_id` set the light's cull mask is that room's layer + layer 1 and the fixture meshes
     are on the room's layer; `flutter` never changes the reported state.
  10. Hiding spots: `interact` calls `enter_hiding`; `begin_enter` noise 0.15 / 0.30 / 0.05 by kind;
      `size`, `view_anchor_offset`, `exit_offset`, `inspect_offset` place the anchors; `shell_visible =
      false` leaves no body mesh and no layer-1 collider; an occupied spot is not interactable and its
      `Front` meshes are on render layer 15 until `finish_exit`; `tear_open()` emits `tear_started` at
      once and `torn_open` 0.55 s later.
  11. Piggy bank: hold 0.8 s -> noise 1.0, flag `bank_smashed`, shard effect played, the `key_study`
      pickup (its `container_id` = `piggy_bank`) becomes available where the level put it.
  12. Front door: by hand without the crowbar -> noise 0.30 + `think_boards`; with it: the first hold on a
      board emits 0.30 once, releasing and resuming the same board emits nothing and keeps its progress,
      3.0 s of hold in all -> 0.90, the board ends at its `board_rest_points` entry and the board-dust
      effect plays, `boards_left` 3 -> 0,
      menace 3 after the first; by hand without the key -> 0.30 + `think_deadbolt`; deadbolt 1.5 s with
      0.20 at every hold start, released early it restarts from zero; drag 2.0 s with 0.50 at every hold
      start, `front_door_started` fired once on the first; then state `open` and `front_door_opened`. A
      `PlayerBase` body entering the exit trigger -> `escaped`. Every noise event of the door has the
      door as `source`.
  13. Inspect props: `think_window` + 0.20 rattle; `think_back_door` + 0.30 rattle.
  14. Every scene's interact collider is on layer 16 (or the documented layer), nothing is on layer 1
      except hiding-spot shells, and every mesh is on render layer 1 unless 5.6 says otherwise.

### 10.5 `stalker`

- **Owns**: files tagged S.
- **Provides**: `scenes/stalker/stalker.tscn` (root extends `StalkerBase`) per 5.7 and section 6.
- **Reads**: brief 2.6 and 6; sound.md 3.2 and 8; level_art A6 (points, routes, scripted moments) and B3
  (build, animations).
- **Acceptance** (`test_stalker.tscn`: a built-in mini level - three rooms and a corridor of `FloorSurface`
  boxes and walls, touching `RoomVolume`s, a `NavigationRegion3D` baked at start with the section 6
  settings, two `DoorBase` doors (one closed, one locked), a `LightBase`, a `HidingSpotBase`, a test
  `DoorBase` registered as `door_front`, patrol / retreat / nest / named points, a `PlayerBase`; durations
  may be shortened through exports, defaults are asserted separately):
  1. Exported defaults equal brief 6.4-6.7 (spot-check 20 values including all four menace columns);
     the model's front is -Z; triangle count of its meshes < 450.
  2. Navmesh has polygons; it walks from one room to another and arrives within 0.6 m; a target on a
     table top (0.75 m above the floor) is re-snapped to the floor.
  3. Closed door on the path: `door_shoved` at t 0, `force_open` called 0.5 s later, moving again at
     1.0 s; target behind the locked door: never passes, `unreachable` handled without errors.
  4. Dormant: a 0.35 noise fires `s1_stir`; a second one inside 10 s does not; a 0.2 noise does not.
  5. Breakout: after `set_flag(bank_smashed)` cues arrive at 0, 2.5, 4.0, 5.5, 6.5, 7.0 s (+/- 0.15), it
     is at `stair_top_point` from 2.5 to 7.0, then state `investigate`, menace 1, flag
     `stalker_released`. First target: with a 0.40 and a 0.60 noise emitted during the 7 s it heads for
     the 0.60 one's position; with none (or only the bank's own smash) it heads for `bank_point`.
  6. Hearing: faint noise -> sub-step `listen` ~2 s then patrol resumes; two faint noises within 6 s ->
     `investigate`; one clear noise -> `investigate` at once; in `stagger` nothing is heard.
  7. Sight: standing player 2.5 m in front in the dark -> `chase` after ~0.5 s with cause `saw_close`;
     crouched at 2.5 m -> not noticed in 3 s; flashlight flag on at 12 m -> noticed (~1.0 s, `saw_light`);
     behind a wall or behind its back -> never; beam rule fires from behind at 8 m.
  8. Chase -> within 1.2 m with a clear line -> `attack` -> after 0.6 s `Game.state == dead` with the
     recorded cause; within 1.2 m but behind a wall or a closed door: no attack; losing sight for 3 s
     ends in `search`.
  9. `apply_hit` during `attack` cancels the kill: `stagger` 2.5 s, `retreat` to the farthest retreat
     point, stays the first-hit time, back to `patrol`; `apply_hit` in `retreat` returns false; a
     house-wide noise during the retreat ends it at once -> `investigate`; a `door_front` board noise
     (0.90) during `stagger` -> `investigate` of the door straight after the stagger.
  10. Bulbs: a lit `LightBase` within 4 m horizontally on its own floor gets `start_dying`; one within
      4 m horizontally on the other floor does not. Switching a light on during `patrol` sends it to that
      room, the bulb ends `burst`, then an 8 s search without inspections.
  11. "Saw you go in": each of the three tests of 5.7 on its own leads to `attack {spot}`, `tear_open()`
      and death `saw_hiding` 1.0 s later; with none of them true the player is not found on entry.
  12. Search with the player hidden in the room's spot the first time (S3): that spot is inspected
      first; `s3_lesson_started` fires when it is in the room within 6 m, with `tut_hold_breath`;
      1.9 s without holding does not kill and 2.1 s does (`heard_breath`); a gasp while it is not at the
      spot gives a 2 s `listen`, not a kill; holding for the inspect time -> it leaves,
      `s3_lesson_ended`, later `first_search_ended`. In a later search the meter is 1.0 s.
  13. Menace 3: it visits the `horseshoe_points` in order and back (A, B, C, B, A...) and never targets a
      `foyer` point. The answer: a clear `door_front` noise during `patrol` -> it stops, faces the door,
      3.0 s of `listen`, then `investigate`; the same noise during `investigate` re-targets with no answer.
  14. Nest return: `Inventory.add_item(crowbar)` -> cues `s6_started`, `s6_stair_pause` (at
      `stair_top_point`, 3 s without a sound), `s6_ended` in order, passing the `s6_waypoints` in order,
      visiting only `nest_search_*` points, flag `nest_return_done`, and back out by the same waypoints.
      Without the order a cellar patrol target is refused.
  15. Footsteps: at patrol speed over 9 m of wood it plays 10 +/- 1 `stalker_step_wood` (stride 0.9);
      crossing a creaky zone adds exactly one creak; each step emits `step_taken`.
  16. End states: after `player_escaped`, and from `DEATH_CUT_S` after `player_died`, its state does not
      change and it plays no sound for 3 s.

### 10.6 `gun`

- **Owns**: files tagged G.
- **Provides**: `scenes/gun/pistol.tscn` per 5.5 (pistol, right hand, muzzle flash, casing and impact
  effects); works as a child of any node under a `PlayerBase` camera.
- **Reads**: brief 5.4, 6.6; sound.md 5; level_art B5.1, B5.3.
- **Acceptance** (`test_gun.tscn`: a `PlayerBase` with a `Camera3D`, the pistol under it, a `StalkerBase`
  10 m ahead, a movable wall, a wood floor with a carpet patch):
  1. Before the pickup the `pistol` action does nothing; after `Inventory.add_item(pistol)` magazine is 2.
  2. Draw takes 0.4 s (noise 0.05) and sets `PFLAG_PISTOL_DRAWN`; holster 0.3 s clears it; the meshes are
     visible only while drawn and all have `layers == Ids.render_bit(14)`.
  3. Shot: noise 1.0, magazine 1, `ammo_changed`, `add_recoil(3, 0.3)` called, the flash light (all
     layers) on and off again within 0.15 s, the casing effect played, casing noise 0.06 about 0.5 s later
     - the hard group on wood, the soft group on carpet.
  4. Aim assist: stalker 3 degrees off centre -> `was_hit` fires; 6 degrees off -> no hit; wall in between
     -> no hit; 19 m away -> no hit.
  5. Two presses 0.2 s apart fire once (0.6 s minimum).
  6. Empty magazine: dry click 0.10, no hit.
  7. Reload with 2 reserve: 2.2 s, noise 0.25, magazine +2, reserve 0; no reload with 0 reserve.
  8. No fire while movement state is `sprint` or `hiding`, while `PFLAG_RELOADING`, or while
     `Game.state == reading`; entering hiding holsters it; nothing fires or sounds after `player_died`
     or `player_escaped`.

### 10.7 `level`

- **Owns**: files tagged L.
- **Provides**: `scenes/level/house.tscn` (built by the builder), the props, `HouseLevel`, the layout data.
- **Reads**: level_art Part A (everything spatial), B1.3 (finishes per room, material ids), B2.3 (render
  layers), Part C (emitter positions); brief 2.3, 3; sound.md 2.2, 9.1, 9.2 (room reverb, ambience layers,
  emitter settings). Uses scenes of the other parallel packages only by path through the builder, with
  placeholders while they are missing.
- **Acceptance** (builder run + `test_level.tscn`, which instances `house.tscn` and awaits `Level.level_ready`):
  1. The builder exits 0, the saved file contains `instance=ExtResource` entries, and re-running without
     `--force` leaves the file untouched.
  2. All 11 rooms have a `RoomVolume` with the boxes of level_art A1.5; no two boxes of different rooms
     intersect by more than 1 mm; summed floor area < 250 m2; each volume's reverb properties and
     `ambience_layers` equal sound.md's room tables.
  3. Every instance id of brief 4 exists (node or reported placeholder): 8 doors, 10 storages, 7 lights
     with bulbs, 7 hiding spots, 10 pickups, 5 notes, `piggy_bank`, both inspect props; and each carries
     the override values of the section 7 table (hinge and swing sides, the six creak pitches of sound.md
     4.1, drawer front sizes, bulb range / energy / colour, hiding sizes and offsets, container ids).
  4. Points: every required id of level_art C2 is registered, with `stair_top_point` in `cellar_stairs`,
     `player_spawn` in `utility_room`, `nest_point` in `cellar`; 12 patrol points with at least 1 per
     ground-floor room and 3 in `hallway`; the stalker's `horseshoe_points` is level_art A6.2's list.
  5. Hazards: the ids and boxes of level_art A5.5 - 10 `creaky_board` (4 / 2 / 2 / 1 / 1 by room),
     `creaky_tread` on treads 3, 6, 10, 3 `debris_patch` (the kitchen one inactive with `activate_on_cue =
     s2_burst`), 1 `dark_zone`.
  6. Door start states and light start states match brief 3.2 and 6.4.
  7. Room graph: the loop kitchen - hallway - foyer - living_room - kitchen is closed; the six dead ends
     have one connection each.
  8. Navmesh bakes in < 2 s as one connected mesh over both floors; no polygon lies more than 0.3 m above
     the floor of the room it is over (no furniture or roof islands; the stair ramp excepted); the first
     path query after `level_ready` succeeds;
     paths exist from `nest_point` to every patrol point and from `player_spawn` to the `door_front`
     doorway; every doorway is crossed by a path; no path leaves the house through `door_front`.
  9. Path lengths (navmesh): `door_cellar` doorway -> `door_child_bedroom` doorway >= 13 m;
     `stair_foot_point` -> `tool_wall_point` >= 9 m; `hide_foyer_closet.get_exit_position()` (its stand
     point) -> `door_front.get_doorway_position()` between 2.0 and 3.0 m; every horseshoe point is >= 6 m
     of path from the front door's working spot.
  10. A `FloorSurface` is found under every patrol point, every threshold and `player_spawn`; all six
      surface ids occur; the twelve threshold strips carry level_art A1.5's surface ids.
  11. Layer-1 bodies exist only under `Rooms` (and in the stalker / player instances, none); `Porch` has
      no collider; the escape trigger lies across the front threshold.
  12. Render layers: every mesh under `Rooms/<room_id>` made by the builder is on that room's layer
      (thresholds and doorway trims on two), prop meshes get it at run time, porch and backdrops are on
      13; furnace glow and stair slit have cull mask = their room's layer + layer 1; no light under
      `Rooms`, `Doors` or `Hazards` has shadows enabled.
  13. Emitters: the 16 `emit_*` nodes of sound.md 9.2 exist at level_art C1's positions, each inside its
      own room's volume, each with `stop_on_cue = s2_started` and `resume_on_cue = s2_emerged`.
  14. Budgets: <= 600 `MeshInstance3D`, estimated triangles < 25 000, 11 light nodes in the level.
  15. Title and porch: in state `title` the title camera is current with `TitleGlow` on and the player
      hidden; in play it is off; `Porch` is hidden until cue `front_door_started`.
  16. `debug_start` (house run as the current scene): each preset leaves the flags, inventory, door and
      light states and positions of the section 7 table; loaded through `Main` the export is ignored.

### 10.8 `ui`

- **Owns**: files tagged U.
- **Provides**: `hud.tscn` (with the vignette and the hiding overlay), `touch_controls.tscn`,
  `screens.tscn`, `theme.tres`.
- **Reads**: brief 9 (v1.1 layout and rules); level_art B6 (looks, anchoring, overlays); sound.md 11.
- **Acceptance** (`test_ui.tscn`; touch is simulated with `Input.parse_input_event`; positions are read
  from the button nodes, never typed into the test, except in check 1):
  1. Layout: at 1920 x 1080 every button's centre and diameter equal brief 9.2 and nothing reaches below
     y 1000. At 1920 x 1440 right / bottom-anchored controls keep their distance from the right and
     bottom edges, PAUSE and the battery keep theirs from the top. Headless and on desktop the safe-area
     extras are 0.
  2. HUD and screens instantiate without errors with no player registered, and again with a `PlayerBase`.
  3. Stick: a touch in the left zone dragged 100 px up -> `Controls.move` is (0, 1); dragged 10 px -> ZERO.
  4. Look: a touch in free space on the right dragged 50 px right -> `consume_look().x` is 50.
  5. With a target set on the player, a touch on INTERACT emits `action_pressed(interact)` and its
     release `action_released` with the held time; two fingers (stick + button) work together.
  6. Look steal: a touch that lands on CROUCH and drags 100 px gives a look delta of 60 px (the first 40
     are discarded) and CROUCH is released normally. A touch that lands on INTERACT, drags 100 px and
     lifts after 0.2 s emits `action_cancelled(interact)` and no `action_released`; the same touch held
     0.4 s emits `action_released`.
  7. Visibility: FIRE only with `PFLAG_PISTOL_DRAWN`; RELOAD only with the pistol drawn, a magazine that
     is not full and reserve ammo > 0 (hidden with reserve 0); PISTOL only after the pickup; INTERACT only
     with a target; the hiding layout (PEEK, HOLD BREATH, EXIT) replaces the play layout while hiding; a
     hidden button takes no touch.
  8. Noise ring: a `NoiseBus` event spawns a pulse; none when `Settings.noise_ring` is false.
  9. Text lines: objective shows 5 s, thought 3.5 s, a tutorial id shows once.
  10. Vignette: opacity 25 % in play, 70 % hiding, 85 % holding breath; one `Sfx.sound_played` of group
      `heartbeat` while holding breath gives exactly one pulse (scale 1.03 and back).
  11. Hiding overlay: the texture follows the spot's kind; `get_peek_amount()` 1.0 opens it as level_art
      B6.6 says; after `tear_started` it is gone by 0.55 s (closet, locker); it is hidden after
      `hiding_exited`.
  12. HOLD BREATH pulses only between the cues `s3_lesson_started` and `s3_lesson_ended`.
  13. Screens follow `Game.state`: title, pause (with the objective line), note text, death line per cause
      (all five), escape lines; their buttons call the `Game` functions; the black cover is opaque at
      `DEATH_CUT_S`.
  14. Options change `Settings` and survive `load_settings()`; the brightness slider runs 0.5-2.0.

### 10.9 `look`

- **Owns**: files tagged K.
- **Provides**: the six surface shaders and their include, `post_retro` and its material, the 85 materials,
  the 78 generated PNGs and their generator, the effect scenes of 5.9. Built right after `foundation` and
  merged before the others start.
- **Reads**: level_art B1 (palette, texture recipes, material table, grime), B2 (rendering values), B4 and
  B5.3 (effects), B6.7 (UI textures); section 8 of this file.
- **Acceptance** (`build_textures.tscn` run + `test_look.tscn`):
  1. `build_textures.tscn` exits 0; a second run produces byte-identical files.
  2. The 55 world PNGs of level_art B1.2 exist with the table's sizes, none over 128 px on a side; the 23
     UI PNGs of B6.7 exist with theirs (icons 64 x 64, `ui_paper` 96 x 96, four overlays 320 x 180).
  3. After `--import`, `git status` shows no new or changed `.import` file, and every texture loaded from
     `res://` has no mipmaps and an uncompressed format (`get_image().is_compressed()` is false).
  4. Every material id of level_art B1.3 (85) loads as a `ShaderMaterial` on the shader the flag table of
     section 8 gives. Spot checks: `floor_wood_study` tint x0.8; `wall_brick` `grime_amount` 0.35 and
     `grime_range` (-2.6, -0.4); `debris_glass` `alpha_cut` 0.5; `viewmodel_atlas` `snap_rows` 360 and
     `min_light` 0.06; `muzzle_flash` on `psx_unlit_add`; `flat_night` has no texture and tint #0E131A.
  5. Every `.gdshader`, and then every material, is put on a visible `BoxMesh` (the post shader on a
     `ColorRect`) for two frames: the run prints no `SHADER ERROR`.
  6. Uniform names: `post_retro` exposes exactly `color_levels` and `dither_strength`; the surface shaders
     expose the uniforms named in section 8 (`RenderingServer.get_shader_parameter_list`), and `uv_rect`
     is settable through `set_instance_shader_parameter`.
  7. Every effect scene of 5.9 loads, its root is an `FxBurst` using `flat_speck` (rain: `rain_streak`),
     amount and lifetime match the table, one-shot ones are not emitting at start and `play()` starts them.
  8. Budget: <= 80 PNG files in all; total decoded size under 4 MB.

---

## 11. Integration order

Done by one integrator after all nine packages pass their own checks. The integrator may edit the two
seam files named below; nothing else changes owner.

1. Merge `foundation`, then `look`, then the seven parallel packages (no file overlaps by construction).
2. Put the final `sfx_manifest.json` and the generated audio under `assets/audio/`; run `--import`; commit
   the `.import` and `.uid` files; `git status` must then be clean after a second `--import`.
3. Rebuild `default_bus_layout.tres` if sound.md changed; run `test_foundation` (check 12 now covers the
   real manifest).
4. Seam 1 - `scenes/player/player.tscn`: instance `scenes/gun/pistol.tscn` as a child of
   `Head/Camera/Viewmodel/WeaponMount`.
5. Run the house builder with `-- --force --strict` now that every sub-scene exists: zero placeholders.
   Commit `house.tscn`. From here on the file is hand-edited, not rebuilt.
6. Seam 2 - `scenes/main.tscn`: instance `hud.tscn` under `HudLayer` and `screens.tscn` under
   `ScreenLayer` (so the owner sees them in the scene tree; `Main` no longer has to add them). The post
   material needs no seam: `Main` loads it by path.
7. Run all nine package tests again on the merged tree, then `test_level` in strict mode (no placeholders
   allowed, every override of the section 7 table checked on the real scenes).
8. Run `test_integration.tscn` (boots `main.tscn` logic headless): title -> `start_run` -> level ready,
   player and stalker registered, navmesh present, world view 640 x 360 with the post material; a stir on
   a 0.35 noise; smash the bank through its interactable -> breakout cues, blows heard once each
   (`Sfx.sound_played`), cellar door `broken`, stalker loose and heading for `bank_point`; force `chase`
   next to the player -> `dead` with a cause, silence rule holds -> `start_run` -> `playing` with
   everything reset (emitters running again, rain bus reset); hide in a spot unseen during a forced
   search -> S3 cues in order; give both items, finish the three boards, deadbolt and drag through the
   interactable API (the stalker answers the first board noise), warp the player into the exit trigger ->
   `escaped`, no world sound afterwards; `go_to_title` -> `title` with the title camera. Twice in a row
   without relaunching.
9. Run `audit_sfx.tscn -- --strict`: every hook resolves to a manifest group with a file on disk (or a
   fallback row). Then compare brief 6.3 with the manifest **both ways**: every row has a group whose
   `noise_loudness` is the row's value (footsteps: the `walk` value), and every group a player action
   plays with `noise_loudness` > 0 has a row. Differences go to the Sound Director; code is not bent to
   hide them.
10. `gdformat --check`, `gdlint`, and a 600-frame headless run of the main scene
    (`--fixed-fps 60 --quit-after 600`) with no failure string.
11. Owner pass in Xogot: open the project (no errors, no re-imported textures - `git status` stays
    clean); play from the title; check the look against level_art B2.4's tests T1-T5 (shaders translate
    for the device only here); touch layout on the phone and on an iPad; sound with headphones. Late
    content is reached by running `house.tscn` directly with `debug_start` = `after_breakout`, `armed` or
    `finale` (section 7), and each package's test scene is a thumb-driven sandbox (3.11).

Open points for the Game Director (implemented as stated until told otherwise): house-wide noises are
heard at perceived 1.0; death-cause precedence in 5.7; starting to sprint cancels a reload; the prompt for
a fourth battery (`carry_full`); INTERACT acts on release, so a hold's first sound comes 0.3 s after the
thumb lands (its total time is unchanged); the texts marked `# COPY: Game Director`.

---

## 12. Changes after review (v1 -> v1.1)

What changed, by theme. Section numbers are this file's.

1. **Packages.** `visuals_ui` is split into `look` (shaders, materials, textures, effect scenes; merged
   before the parallel build) and `ui`. Nine packages; every package lists the level_art and sound.md
   sections it reads (10). `SfxEmitter3D`, `FxBurst` and `LookSettings` are foundation classes.
2. **Look** (1, 3.10, 3.12, 8, 9): 360 rows sized in whole device pixels by `Main` (no `stretch_shrink`);
   snap grid in rows with square cells and a per-material override; affine 0; exponential fog with the
   depth-fog fallback; brightness 0.5-2.0 on ambient and glow only; the post shader is dither + colour
   depth only; importer defaults that stop Xogot re-importing textures; shadow atlas with one 512 px
   slot; render layers 1-15 and light cull masks; material ids, texture counts and budgets are level_art's.
3. **Player** (5.1-5.4): glow light, torch-hand viewmodel, head bob and shakes; creaky zones force a
   step on entry; breathing and the flashlight buzz are retriggered one-shots; flashlight looks from
   level_art B2.5; the dark-zone button changes no state.
4. **Input** (3.3, 5.2, 5.8): `Controls.cancel` / `action_cancelled`; INTERACT acts on release or at
   0.3 s of hold; 40 px look steal; safe-area and iPad anchoring; RELOAD visibility; headless-safe insets.
5. **Hiding** (3.9, 5.6, 5.8): per-instance size and anchors; the spot's front goes to render layer 15
   while occupied and the HUD overlay draws the slats; one vignette, in the HUD; `tear_started` /
   `torn_open`; hidden kills take `TEAR_OPEN_S`.
6. **Doors and interactables** (5.6, 7): fixed hinge and swing side, `creak_pitch`, light strip;
   `CellarDoor` owns the S1 visuals and the S2 blows and burst; front door hand-try, pry noise once per
   board, `front_door_started`; storages own their pickups; bulbs carry level_art's values and cull masks.
7. **Stalker** (5.7, 6): brief v1.1 rules - S2 first target, "saw you go in", S3 lesson and its cues,
   the horseshoe, the answer, retreat ended by house-wide noise, board during stagger, S6 waypoints;
   attack needs a clear line; bulb and flicker distances are horizontal on the same floor; shove at
   0 / 0.5 / 1.0 s; P0 / P1 animation split; footsteps by sound.md's strides, feet planted on them.
8. **Audio** (3.7, 4): fallbacks and missing clips; pools 16 + 12 with the short-clip stealing rule; 2D
   loops survive `reading`; data-driven `ducks`, `rain_states`, per-kind hidden cut-off; tension and
   heartbeat as thin mechanisms over sound.md's tables; end-state gate; emitters stop and resume on cues;
   room volumes must not overlap; the audit walks Dictionary and Array exports.
9. **Navigation and level** (6, 7): synchronous map updates and a wait for the first map iteration;
   ceilings without colliders, island filter and target re-snap; threshold strips; two-faced walls;
   porch without collision; per-instance override table; `debug_start`; title glow.
10. **Tests and CI** (0, 3.11, 10, 11): `--fixed-fps 60`, frame-based watchdog, 1920 x 1080 headless
    window, tests free their nodes, `SHADER ERROR` fails a run, `max-public-methods: 40`, member order,
    clean `git status` after `--import`, sandbox HUD on the phone.

What the other documents should mirror (their owners decide; nothing here overrides them):

| Document | Item |
|---|---|
| sound.md | Its export table for the audio backend should name `rain_bus`, `end_state_buses`, `ducks` (rows D1-D6 with trigger, bus, depth, attack, hold, release; this replaces `s2_duck_db` / `s2_duck_fade_s`), `rain_states`, `fallback_groups`, `hidden_cutoff_hz` as a Dictionary by spot kind, and the tension / heartbeat / settle / thunder exports of 4.8-4.10 |
| sound.md, manifest | `board_pry_start` loudness 0.30 (brief 6.3) and "no noise event when a board is resumed"; hook-owner row `visuals_ui` becomes `ui`; the cellar door is the single owner of the S2 blows and burst; creaks on "the first foot placed in the zone" |
| sound.md | The stalker's stride table (3.2) is now the only one: level_art B3.3 plants a foot on each of its footsteps. The section numbers sound.md cites in this file (4.1-4.13, 5.5) are unchanged |
| level_art.md | Its v1.1 already agrees on the navigation bake (section 6), model front -Z, the GDScript texture tool, the stair points and `nest_search_1..4`. To note: `hide_hall_closet` is built with a body 0.9 m deep (the niche plus the wall's thickness behind its door); its references to tests 10.7.9 and 10.7.10 still point at the right checks |
| level_art.md | Atlas cells are chosen per mesh with the `uv_rect` instance parameter (8); specks use `flat_speck` (opaque), so the P2 beam dust is drawn at 25 % strength, not 25 % alpha, unless a blended speck material is added to B1.3 |
| brief.md | The open points listed at the end of section 11 |

## 13. Plan lock (continuity pass after sound.md v1.1)

sound.md v1.1 was finished after this file's v1.1. The Game Director's lock pass wrote its accepted asks
(sound.md Appendix B2) into the sections they belong to; no signature of `Sfx`, `Level`, `Game` or any
base class changed, and no file moved between packages.

| Where | What changed |
|---|---|
| 4.1 | exports `near_boost_db`, `near_ceiling_db`; `fallback_groups` gains `wood_splinter` and `board_drop`, loses `ui_confirm` (not a group) |
| 4.3 | per-voice `max_db` (the near-field rule) replaces the fixed 3.0; `level_cleared` fades voices over 0.3 s |
| 4.5 | the listener for occlusion is where the player stands (feet + 0.3 m), not the camera |
| 4.8 | `settle_quiet_after_stir_s`; the Director plays the sash drop 0.3 s after `run_started` |
| 3.9, 4.11, 7, 10.7 | `SfxEmitter3D.end_on_cue`; 16 emitters (`emit_foyer_porch_rain` added) |
| 5.1 | stair strides, the stop step, the bump rule |
| 5.6 | front door: `sfx_boards_tried` and the three release layers; hiding spot: `tear_delay_s`, `sfx_tear_layer` |
| 5.7 | stalker `strides` keys and values of sound.md 3.2 |
| 5.8 | `sfx_confirm` plays `ui_tap` |

The open points of section 11 are ruled on in brief.md section 13 (all accepted as implemented; the
missing texts are given there).

---

# First review of the joined game - rulings

Written after the first review of the joined game (`docs/reviews/qa1_tech.md`, findings TEC-01 to TEC-11).
Everything above stays as the record of what was first asked. **Where a ruling below differs from the text
above, the ruling wins.** Each one names the lines it replaces. T1 to T6 describe the game as it was built
(the spec was stale); T7 to T13 are new rulings and name the finding that explains them.

## T1. Scene and resource file formats (replaces "hand-written `format=3`, or saved by a headless builder scene" in ground rule 4 of section 0)

Every hand-written `.tscn` and `.tres` is `format=3`: 188 of the 189 files. `scenes/level/house.tscn` is
the one file the engine wrote, and Godot 4.4 gave it `format=4` because it stores its 168 merged mesh
arrays as bytes. That header is correct and stays. Rules:

- A file the engine saved keeps the header the engine wrote. Nobody changes it by hand.
- `house.tscn` is changed only in the scene editor (Xogot or Godot), never as text. A save from the editor
  is fine: the engine rewrites the file and keeps its ids.
- The builder (`scenes/tools/build_house.tscn`) is not run again.
- The project needs Godot 4.4 or later (`config/features`, the `.uid` files, format 4). Godot 4.3 and
  later read format 4.

## T2. File tree (adds to section 2; nothing is removed)

Files that exist beyond the tree, all inside their package's folders:

| Package | Files |
|---|---|
| foundation (tests) | `scripts/test/test_integration_world.gd`; `scripts/test/selftest/selftest_clean.gd`, `selftest_error_in_run.gd`, `selftest_error_in_helper.gd`, `selftest_error_in_game_code.gd` with their scenes in `scenes/test/selftest/` |
| look | `scripts/tools/texture_painter.gd`, `texture_recipes_surfaces.gd`, `texture_recipes_props.gd`, `texture_recipes_ui.gd` |
| audio_runtime | `scripts/test/test_audio_runtime_spec.gd` |
| gun | `scripts/test/test_gun_player.gd` |
| stalker | `scripts/test/test_stalker_cases.gd` |
| level | `scripts/tools/house_builder.gd`, `scripts/tools/house_layout_items.gd`, `scripts/test/test_level_spec.gd` |
| ui | `scripts/test/test_ui_screens.gd` |
| tests and tools | `scripts/test/playthrough_bot.gd`, `test_playthrough_route.gd`, `test_playthrough_checks.gd`, `test_playthrough_body.gd`, `test_playthrough_encounters*.gd`; `scenes/test/test_playthrough_route.tscn`, `test_playthrough_encounters.tscn`; `tools/run_tests.sh`; `tools/render/` (frame renderers and their README); `tools/sfx/` (the sound pipeline) |

`tools/` and `docs/` each hold a `.gdignore`: the engine does not import them.

## T3. `Sfx`, `LookSettings`, `Main`, `Controls`, `Level` as built (adds to 3.3, 3.5, 3.7, 3.10, 3.12)

- `Sfx.get_groups()` clashes with the engine's `Node.get_groups()`. It keeps its name; a normal call
  returns the group names in no fixed order, `Sfx.call(&"get_groups")` returns them sorted.
- `Sfx.set_backend(backend)` exists so a test can swap the backend. Game code never calls it.
- `Sfx.set_volume(handle, v)` sets the voice's whole level (clip level plus offset), not an offset on top.
- `LookSettings.load_or_default()` and `Main._last_globals` exist for tests that cannot read shader globals
  back in a headless run.
- Switching `Controls.enabled` off cancels every held action except `pause` and zeroes move and look.
- `Level.can_stalker_reach()` returns true for an empty or unknown room id.
- The surface shaders' texture uniform is named `albedo_texture`, and every surface shader holds a
  `discard` for its alpha cut.

## T4. `TestCase` and the test run (replaces `func run() -> void` and the paragraph "In `_ready`, headless: ..." of 3.11, and the per-suite command list as the way to run everything)

- `func run() -> bool`: every override ends with `return true`. A run that stops early on a script error
  returns false and the harness reports `TEST FAIL: run() did not reach its end`.
- Order at the end of a headless run: free every child of the test scene, wait two frames, read this run's
  engine log (`user://logs/godot.log`, or the path given with `--log-file`) and fail on every line that
  holds `SCRIPT ERROR`, `ERROR:`, `Parse Error` or `SHADER ERROR`, then print `TEST PASS: <test_name>
  (<n> checks)` or one `TEST FAIL: <label>` line per failure, then quit with 0 or 1. A log that cannot be
  read is itself a failure. (The earlier text printed first and freed afterwards, and did not read the log.)
- Four self-test scenes in `scenes/test/selftest/` prove the harness: one clean run, and an error in
  `run()`, in a helper script and in game code, each of which must fail.
- `tools/run_tests.sh <out_dir> [name]` is the one command for the whole run: the import, eleven test
  scenes (foundation, look, audio_runtime, interactables, player, gun, stalker, level, ui, integration,
  playthrough_route) and the four self-tests, 16 steps, each under `flock` and `timeout` with
  `--fixed-fps 60`. It takes about two minutes on a desktop and needs Godot 4.4, `flock` and `timeout`.
- No file under `scripts/test/` grows past 900 lines; a file that would is split into a second script of
  check functions that take the `TestCase` (as `test_ui.gd` and `test_ui_screens.gd` are). gdlint's limit
  is 1000. (TEC-07)

## T5. `fallback_groups` default (replaces the paragraph "`fallback_groups` default ..." of 4.1; the last two rows are new since section 13, from sound.md F4)

Ten rows, one level deep:

| Group that may be cut | Plays instead | Level | Pitch |
|---|---|---|---|
| `pickup_ammo` | `pickup_battery` | 0 dB | 1.0 |
| `pickup_pistol` | `pickup_battery` | 0 dB | 1.0 |
| `casing_soft` | `casing_hard` | -6 dB | 1.0 |
| `stalker_attack` | `stalker_shriek` | 0 dB | 1.0 |
| `stalker_retreat` | `stalker_shriek` | 0 dB | 1.0 |
| `ui_note_close` | `note_pickup` | 0 dB | 1.0 |
| `wood_splinter` | `door_shove` | -3 dB | 1.0 |
| `board_drop` | `drawer_shut` | 0 dB | 0.7 |
| `door_locked_rattle` | `door_latch` | +8 dB | 0.85 |
| `ear_ring` | `breath_pressure` | -6 dB | 1.5 |

Any other cut group plays nothing; its noise event, if it has one, is still emitted.

## T6. Stalker `state_changed` order, and what was not built (adds to 3.9 and 5.7)

- `StalkerBase.state_changed(new, previous)` is emitted **before** the new state's `enter()` runs. A
  handler must not call `force_state()` in the same call: the pending `enter()` would undo it. Use a
  deferred call (`CONNECT_DEFERRED` or `call_deferred`). No game code does this today; a test did.
- `StalkerAudio.end_inspect` exists. The stalker's tuning arrays are stored in `stalker.tscn`.
- Not built, and no technical ruling is made on them here: the P2 torch dazzle, the P1 dressing, the
  stalker's P1 head dip in doorways.

## T7. The app losing focus (adds to 3.4; TEC-02)

`Game` reacts to `NOTIFICATION_APPLICATION_FOCUS_OUT` and to `NOTIFICATION_APPLICATION_PAUSED`: if `state`
is `playing` it calls `pause()`. In every other state nothing happens. Nothing happens on focus-in or
resume: the game never resumes by itself. No signal and no public function is added.

## T8. Options controls (adds to 5.8 and 10.8 test 14; TEC-01)

The look-sensitivity adjuster is the first row of Options, reached from the title and from the pause
screen: 0.5 to 2.0 in steps of 0.05, default 1.0, applied at once (`player.gd` reads
`Settings.look_sensitivity` every physics frame) and saved in `user://settings.cfg`.

- Every slider of Options takes touches in a rectangle at least 380 x 84 canvas px; every toggle in one at
  least 84 x 84. What is drawn stays as level_art B6.4 says (2 px line, 28 px handle, 28 px box).
- Every slider row has a `Label` named `Value` between its label and its slider: sensitivity and
  brightness as `1.00x`, volume as `80 %`, following the handle while it is dragged.
- Rule for every later menu: no control a thumb must hit is smaller than 84 x 84 canvas px, and at least
  one test works each kind of control through an input event, not by setting its value.

## T9. `Main`: debug start and the readout (adds to 3.10; replaces the sentence "`debug_start` is ignored when the house is loaded by `Main`, so it can never leak into the real game" of section 7 and the last sentence of step 11 in section 11; TEC-03, TEC-04)

- `Main` exports `debug_start` (`@export_enum("start", "after_breakout", "armed", "finale")`, a `String`,
  default `start`) and `show_perf: bool = false`.
- When `debug_start` is not `start`, every run `Main` starts applies it: after the level is ready and
  right after `Game.begin_play()`, `Main` calls the level root's `apply_debug_start()` if the root has it.
- `scenes/main.tscn` holds `ScreenLayer/DebugLine` (a `Label` drawn above the screens: top centre, 12 px
  from the top, small text at 60 % opacity, mouse filter ignore, processing always). It reads
  `DEBUG START: <preset>` while a preset is active and, while `show_perf` is true,
  `fps <n>  draws <world>+<shadow>  objects <n>` refreshed twice a second from `WorldViewport`'s render
  info; both texts are joined by `  |  `. It is hidden when it has nothing to show.
- The committed `main.tscn` has `debug_start` at `start` and `show_perf` off, and a test says so. That is
  what now keeps a debug start out of the real game.
- `HouseLevel.debug_start` is still ignored under `Main`. The direct run of `house.tscn` stays, as a
  coder's sandbox only: it has the HUD but none of the screens, so a note or a pause cannot be left and
  there is no death screen and no options. The owner reaches late content through `Main.debug_start`.

## T10. The `finale` preset (replaces the `finale` row of the `debug_start` table in section 7; TEC-06)

| `debug_start` | State it sets up |
|---|---|
| `finale` | `armed` plus: `crowbar`, flag `nest_return_done`; player in the foyer 1.5 m from `door_front`, facing it; **stalker in `patrol` at `nest_point`** (the cellar), where the real game has it after the crowbar scene. A player who does nothing is still alive 10 s later |

## T11. Torch exports (adds to 5.3; TEC-05)

`Flashlight` has `start_on: bool = true` (the torch is lit when a run begins) and
`cast_shadow: bool = true` (the light casts a shadow exactly when it is true; the script no longer forces
the shadow on).

## T12. Performance budget (replaces the rows "3D resolution", "Draw calls in view" and "Mesh nodes in the house" of section 9 and its last sentence "If the frame rate is short ..."; TEC-04, TEC-08)

| Item | Budget |
|---|---|
| 3D resolution | about 360 rows (`LookSettings.target_rows`, range 240-540); 270 and then 240 are the fallbacks. The 216 of the earlier text cannot be set |
| Draw calls in view | at most 600 in the world pass in the worst view (one end of the hallway, looking along it, bulb and torch on), read on the phone with `Main.show_perf`. By count the build is at 450-600; the earlier 250 was never reachable without occlusion culling |
| Mesh nodes | 625 `MeshInstance3D` visible at the start of a run, counting player, pistol and stalker (210 props, 167 shell pieces, 163 parts of interactables, 32 door parts, 33 stalker, 12 hazards, 7 player, 1 backdrop), 242 more hidden. Ceiling: 650 visible |
| Run (re)start | under 1.5 s on the phone, judged by the owner. If it is slower, `Main` keeps the loaded house scene for as long as the app runs |

Measured on the build machine: 8816 triangles in the level, navmesh bake about 20 ms (260 polygons),
12.7 MiB of sound on disk, 15 light nodes with one shadow caster.

If the frame rate is short on the owner's phone, one value at a time, in this order:

1. `assets/look/look.tres`: `target_rows` 360 -> 270 (then 240). If the frame rate does not move, the
   pixels are not the limit: put it back.
2. `Flashlight` in `scenes/player/player.tscn`: `use_cookie` off.
3. Root of `scenes/level/house.tscn`: `prop_cull_m` 0 -> 12. (The 24 of section 7 and level_art B2.2 does
   nothing in a house 22 m long.)
4. `Flashlight`: `cast_shadow` off.

"P1 deco off" is withdrawn: no P1 dressing was built.

## T13. What the owner's README holds (adds to 10.1; TEC-09)

`README.md` is the owner's manual. Its sections, in order: what it is; open and play in Xogot; controls
(touch, then keyboard); options (where they are and every row with its range); what to try first; debug
starts (`Main.debug_start`, and the warning not to play `house.tscn` by itself); frame rate
(`Main.show_perf` and the four steps of T12); where the numbers live (`look.tres`, the player's
`look_deg_per_px`, the `Flashlight` exports, the touch layout exports, `stalker.tscn`,
`audio_runtime.tscn`, `balance.gd`, `game_text.gd`); editing the house (T1); tests and CI (T4); export
note, bus rebuild and layer tables. The full list of facts is in `docs/reviews/qa1_tech.md`, TEC-09.
