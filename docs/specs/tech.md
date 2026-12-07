# NOT A SOUND - Technical Architecture (v1)

Author: Technical Director. This document owns code architecture, file tree, APIs and work packages.
Numbers, ids and rules come from `brief.md` (Game Director) and are only repeated here where code needs a
name for them. Floor plan, props, materials and look values come from `level_art.md`. Bus names, effect
values, mix values, fade times and every sound group come from `sound.md` / `sfx_manifest.json`.
Where this file says "(sound.md)" or "(level_art.md)" the value is read from there, never invented.

Project root: `projects/not-a-sound/` (all `res://` paths below are relative to it). Engine: Godot 4.4.1,
GDScript only, static typing everywhere, `mobile` renderer.

---

## 0. Ground rules for every coder

1. **Cross-package rule.** A script may reference by `class_name` only: Godot built-ins, classes owned by
   `foundation` (section 3), and classes of its own package. It may never name a class or load a scene of
   another non-foundation package. Everything that crosses a package boundary goes through a
   foundation-owned autoload, a foundation-owned base class ("contract"), or a signal on one of those.
   This is what lets seven packages be built at the same time.
2. **Input rule.** Nothing inside the 3D world reads input events (`_input`, `_unhandled_input`, `Input.*`).
   World code reads the `Controls` autoload only. Touch lives in the HUD; a keyboard/mouse fallback lives
   inside `Controls`; tests drive `Controls` directly.
3. **Sound rule.** Outside package `audio_runtime`, no script or scene contains an `AudioStreamPlayer*`.
   Every sound goes through `Sfx` (or an `SfxEmitter3D` node placed in a scene). A sound the player causes is played with
   `Sfx.play_noise(...)` so the stalker hears it. Every sound hook is an exported `StringName` property whose
   name starts with `sfx_` (group name) or `sfxp_` (group prefix completed with a surface id); its default
   value is the group name from `sound.md`. The audit tool (4.13) walks these properties.
4. **Scenes are real.** Node trees live in `.tscn` files (hand-written `format=3`, or saved by a headless
   builder scene - Godot then writes the file, which guarantees valid ids). Code may add nodes at runtime
   only for pooled audio voices, HUD noise-ring pulses and the level instance swap in `Main`.
   Tunables are `@export` with the brief's value as the default. A number used by one package is an export
   in that package; a number used by several packages is a constant in `Balance` (3.1).
5. **Conventions.** Metres, seconds, degrees in exports (convert to radians in code). +Y up, a scene's
   forward is local -Z, scene origins sit on the floor. Ground-floor walking surface is y = 0.
   Files `snake_case`, classes `PascalCase`, signals past tense. gdlint limits: 120 columns, 1000 lines per
   file (aim for under 350), prefix unused parameters with `_`. Run before finishing:
   `gdformat projects/not-a-sound && gdlint projects/not-a-sound`.
   If gdformat cannot parse a construct (typed `Dictionary[K, V]`, `@export_tool_button`), do not use it.
6. **Time and pause.** Gameplay logic runs in `_physics_process` (60 Hz). `reading` and `paused` set
   `get_tree().paused = true`; world nodes keep the default process mode (pausable). Use
   `get_tree().create_timer(t, false)` (second argument `false` = stops while paused) or accumulate delta.
   Never use wall-clock time for gameplay.
7. **Headless facts.** `godot --headless` has no renderer: shaders are not compiled, so shader errors do not
   show. Always run `godot --headless --path projects/not-a-sound --import` once before any other headless
   command (it builds the `class_name` cache, `.uid` files and imports audio/textures). Commit `*.import`
   and `*.uid` files; never commit `.godot/`.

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
| display | `window/stretch/mode` | `"canvas_items"` | UI at native sharpness; the 3D world is low-res through a SubViewport (section 8) |
| display | `window/stretch/aspect` | `"expand"` | wide phones get extra width (19.5:9 gives 2340 x 1080), never bars |
| display | `window/handheld/orientation` | `4` (sensor landscape) | both landscape directions |
| input_devices | `pointing/emulate_touch_from_mouse` | `true` | desktop mouse drives the touch HUD (repo rule) |
| input_devices | `pointing/emulate_mouse_from_touch` | `true` (default) | menu `Button`s work by touch |
| rendering | `renderer/rendering_method`, `renderer/rendering_method.mobile` | `"mobile"` | |
| rendering | `textures/vram_compression/import_etc2_astc` | `true` | |
| rendering | `environment/defaults/default_clear_color` | `Color(0, 0, 0, 1)` | |
| rendering | `lights_and_shadows/positional_shadow/atlas_size` and `.mobile` | `1024` | one shadow caster |
| rendering | `lights_and_shadows/positional_shadow/soft_shadow_filter_quality` and `.mobile` | `0` (hard) | cheap, crisp |
| physics | `common/physics_ticks_per_second` | `60` | |
| navigation | `3d/default_cell_size`, `3d/default_cell_height` | `0.1`, `0.1` | must equal the NavigationMesh values (section 6) |
| audio | `buses/default_bus_layout` | `"res://default_bus_layout.tres"` | built from sound.md |
| audio | `general/ios/session_category` | `3` (Playback) | exported builds play with the ringer switch off. Inside Xogot the host app decides; tell the owner to use headphones with the ringer on |
| debug | `gdscript/warnings/untyped_declaration` | `1` (warn) | static typing |
| shader_globals | `psx_snap_resolution` | `{ "type": "vec2", "value": Vector2(320, 180) }` | section 8; value from level_art.md |
| shader_globals | `psx_affine_amount` | `{ "type": "float", "value": 1.0 }` | section 8 |

Do not set a custom theme, an `[input]` action map, or Jolt physics (default Godot Physics 3D is used).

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
| 1 | `world` [1] | All static geometry: floors, walls, ceilings, stair ramp, furniture, hiding-spot shells. The only layer the navmesh bake reads |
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
| Line of sight: stalker sight, gun, peek | - | 3 (world + doors) |
| Surface probe ray / hazard point query | - | 1 / 64 (areas) |
| Stalker `DoorRay` | - | 2 |
| `NavigationMesh.geometry_collision_mask` | - | 1 |
| Every pooled `AudioStreamPlayer3D.area_mask` | - | 32 (default is 1 - must be changed) |

**Input approach.** Touch first: `InputEventScreenTouch` / `InputEventScreenDrag` are handled only by the
HUD's `TouchControls` (multi-touch, section 5.8) which writes into `Controls`. Keyboard/mouse fallback,
for desktop testing only, is implemented inside `Controls` with raw key checks (no InputMap entries):
WASD move, hold right mouse button + move = look, `E` interact (hold = slow), left Ctrl fire, `R` reload,
`C` crouch, `Shift` sprint, `F` flashlight (hold = swap), `Q` pistol, `Esc` pause, `V` peek, `Space` hold
breath, `X` exit hiding. Because `emulate_touch_from_mouse` is on, a left click also works on the touch HUD.

---

## 2. File tree

Owner tags: **F** foundation, **A** audio_runtime, **P** player, **I** interactables, **S** stalker, **G** gun,
**L** level, **V** visuals_ui, **SP** sound pipeline (not a coding package). One owner per file.

```
project.godot                              F  settings above
default_bus_layout.tres                    F  generated from sound.md by scenes/tools/build_bus_layout.tscn
icon.svg                                   F  plain dark icon
README.md                                  F  how to open, run, test; layer table; edit workflow for the house

autoload/settings.gd                       F  options, persisted to user://settings.cfg
autoload/controls.gd                       F  input state (move, look, actions) + keyboard fallback
autoload/inventory.gd                      F  items and counts
autoload/noise_bus.gd                      F  noise events + the hearing formula
autoload/level.gd                          F  registry of rooms, doors, lights, spots, hazards, points; room graph
autoload/sfx.gd                            F  manifest, group picking, noise emission; forwards playback to the backend
autoload/game.gd                           F  game state, flags, menace, objectives, cues, win/lose flow

scripts/core/ids.gd                        F  Ids: every canonical id from brief 4 as StringName constants
scripts/core/balance.gd                    F  Balance: numbers shared by more than one package
scripts/core/game_text.gd                  F  GameText: notes, objectives, thoughts, prompts, tutorials, screen lines
scripts/core/noise_event.gd                F  NoiseEvent (RefCounted)
scripts/core/sfx_clip.gd                   F  SfxClip (RefCounted): one manifest entry
scripts/core/sfx_backend.gd                F  SfxBackend: abstract playback engine the Sfx autoload drives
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
scripts/core/main.gd                       F  Main: world viewport, level load / reload
scripts/test/test_case.gd                  F  TestCase: headless assertion harness
scripts/test/test_foundation.gd            F
scripts/test/test_integration.gd           F  full-loop smoke test (section 11)
scripts/tools/build_bus_layout.gd          F  writes default_bus_layout.tres

scripts/audio/audio_runtime.gd             A  AudioRuntime (extends SfxBackend): pools, voices, loops, occlusion routing
scripts/audio/sfx_voice.gd                 A  SfxVoice: one playing sound (handle, player node, fades, follow target)
scripts/audio/audio_director.gd            A  reacts to Game / Level / player / stalker signals; owns the parts below
scripts/audio/ambience_layers.gd           A  per-room 2D loop layers with crossfade
scripts/audio/tension_layer.gd             A  drone layers driven by stalker state
scripts/audio/heartbeat.gd                 A  heartbeat while hiding
scripts/audio/thunder.gd                   A  thunder scheduler + hearing mask (P1)
scripts/audio/sfx_emitter_3d.gd            A  SfxEmitter3D: level-placed loop / random one-shot emitter
scripts/tools/audit_sfx.gd                 A  manifest and sound-hook audit
scripts/test/test_audio_runtime.gd         A

scripts/player/player.gd                   P  Player (extends PlayerBase): wiring, flags, look
scripts/player/player_movement.gd          P  movement states, crouch, sprint, stamina, winded
scripts/player/player_footsteps.gd         P  stride counter, surface probe, footstep + creak noises
scripts/player/player_interaction.gd       P  targeting, tap / hold logic, busy
scripts/player/flashlight.gd               P  battery, swap, low stutter, proximity flicker, forced off
scripts/player/player_hiding.gd            P  enter / exit / peek, view limits
scripts/player/player_breath.gd            P  breath meter, gasp, breathing sounds
scripts/player/player_death.gd             P  death camera
scripts/test/test_player.gd                P

scripts/gun/pistol.gd                      G  Pistol: draw, fire, aim assist, dry fire, reload, casing
scripts/gun/muzzle_flash.gd                G  0.08 s light + sprite
scripts/test/test_gun.gd                   G

scripts/interactables/door.gd              I  Door (extends DoorBase): quick / slow, lock, shove
scripts/interactables/front_door.gd        I  FrontDoor (extends DoorBase): boards, deadbolt, drag, exit trigger
scripts/interactables/cellar_door.gd       I  CellarDoor (extends DoorBase): padlock rattle, bursts on cue
scripts/interactables/storage.gd           I  Storage: drawer / cabinet, quick / slow, holds pickups
scripts/interactables/pickup.gd            I  Pickup: item into Inventory
scripts/interactables/note.gd              I  Note: opens the reading screen
scripts/interactables/light_switch.gd      I  LightSwitch (extends LightBase)
scripts/interactables/ceiling_bulb.gd      I  CeilingBulb: OmniLight3D + bulb mesh, flicker, burst
scripts/interactables/hiding_spot.gd       I  HidingSpot (extends HidingSpotBase): door / slat animation, sounds
scripts/interactables/breakable.gd         I  Breakable: piggy_bank
scripts/interactables/inspect_prop.gd      I  InspectProp: thought line (+ optional rattle)
scripts/test/test_interactables.gd         I

scripts/stalker/stalker.gd                 S  Stalker (extends StalkerBase): wiring, config exports
scripts/stalker/stalker_brain.gd           S  state machine host, orders (nest return), menace numbers
scripts/stalker/stalker_state.gd           S  StalkerState: base class of the nine states
scripts/stalker/states/state_dormant.gd    S  + state_breakout.gd, state_patrol.gd, state_investigate.gd,
                                              state_search.gd, state_chase.gd, state_attack.gd,
                                              state_stagger.gd, state_retreat.gd (one file each)
scripts/stalker/stalker_senses.gd          S  hearing, sight, beam, bulb killing
scripts/stalker/stalker_locomotion.gd      S  path following, door shoving
scripts/stalker/stalker_audio.gd           S  footsteps per surface, breath, throat clicks, vocals
scripts/stalker/stalker_visual.gd          S  primitive body, procedural poses
scripts/test/test_stalker.gd               S

scripts/level/house_level.gd               L  HouseLevel: nav bake, point registration, title mode, direct-run mode
scripts/level/title_camera.gd              L  slow sway
scripts/level/lightning_flash.gd           L  window flicker on the thunder cue (P1)
scripts/tools/house_layout.gd              L  HouseLayout: data tables transcribed from level_art.md
scripts/tools/build_house.gd               L  builds and saves scenes/level/house.tscn
scripts/test/test_level.gd                 L

scripts/ui/hud.gd                          V  HUD root: visibility rules of brief 9.1
scripts/ui/touch_controls.gd               V  multi-touch router -> Controls
scripts/ui/touch_button.gd                 V  one on-screen button (action, radius, hold)
scripts/ui/touch_stick.gd                  V  floating move stick
scripts/ui/reticle.gd                      V  centre dot / ring / cross, hold ring, noise ring
scripts/ui/prompt_label.gd                 V  interaction prompt
scripts/ui/status_panel.gd                 V  battery, key items, ammo, stamina arc, breath ring
scripts/ui/text_lines.gd                   V  objective, thought and tutorial lines
scripts/ui/screens.gd                      V  screen switching by Game.state, black cover, fades
scripts/ui/title_screen.gd                 V
scripts/ui/pause_screen.gd                 V
scripts/ui/options_panel.gd                V
scripts/ui/note_screen.gd                  V
scripts/ui/death_screen.gd                 V
scripts/ui/escape_screen.gd                V
scripts/ui/world_view_fx.gd                V  assigns and drives the post-process material on the world view
scripts/tools/build_textures.gd            V  generates the PNG textures and icons
scripts/test/test_visuals_ui.gd            V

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
scenes/level/props/<prop_id>.tscn          L  one per prop in level_art.md's prop table
scenes/ui/hud.tscn                         V
scenes/ui/touch_controls.tscn              V
scenes/ui/screens.tscn                     V
scenes/tools/build_bus_layout.tscn         F
scenes/tools/build_house.tscn              L
scenes/tools/build_textures.tscn           V
scenes/tools/audit_sfx.tscn                A
scenes/test/test_foundation.tscn           F  + test_integration.tscn
scenes/test/test_<package_id>.tscn         one per package, owned by that package

assets/audio/sfx_manifest.json             SP (foundation copies the spec's file in; the pipeline overwrites it)
assets/audio/sfx/<category>/<id>.wav|.ogg  SP
assets/shaders/psx_lit.gdshader            V  world material shader
assets/shaders/psx_unlit.gdshader          V  self-lit things (bulb glass, furnace mouth, muzzle sprite)
assets/shaders/post_retro.gdshader         V  dither + colour depth + brightness + vignette + fade
assets/materials/post_retro.tres           V  ShaderMaterial for the world view
assets/materials/<material_id>.tres        V  one per material id in level_art.md
assets/textures/<texture_id>.png           V  generated, <= 128 px
assets/ui/theme.tres, assets/ui/icons/*.png, assets/ui/fonts/*   V
```

---

## 3. Autoloads and core APIs (all owned by `foundation`, all working, not stubs)

Every signature below is exact. Bodies are the foundation coder's job; behaviour notes are binding.
Base classes ship with a simple working default behaviour so other packages can use them as test doubles
(`PlayerBase.new()`, `DoorBase.new()`...).

### 3.1 `Ids`, `Balance`, `GameText`

`Ids` (`class_name Ids`, constants only). One `const NAME: StringName = &"id"` per id in brief 4, named
with a kind prefix + upper-case id, plus one `Array[StringName]` per kind:

| Kind | Prefix | Array |
|---|---|---|
| Rooms | `ROOM_` | `ROOMS` |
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
| Stalker states / sub-steps | `STALKER_` / `SUB_` | `STALKER_STATES` |
| Game states | `STATE_` | `GAME_STATES` |
| Progress flags | `FLAG_` | `PROGRESS_FLAGS` |
| Death causes | `DEATH_` | `DEATH_CAUSES` |
| Control actions | `ACT_` | `ACTIONS` = `interact, fire, reload, crouch, sprint, flashlight, pistol, pause, peek, hold_breath, exit_hide` |
| Cues (below) | `CUE_` | `CUES` |
| Tutorials | `TUT_` | `TUTORIALS` = `tut_move, tut_look, tut_flashlight, tut_crouch, tut_door, tut_sprint, tut_hide, tut_hold_breath, tut_peek, tut_battery_swap, tut_pistol` |
| Physics layer bits | `LAYER_WORLD = 1`, `LAYER_DOORS = 2`, `LAYER_PLAYER = 4`, `LAYER_STALKER = 8`, `LAYER_INTERACTABLES = 16`, `LAYER_ROOMS = 32`, `LAYER_HAZARDS = 64` | - |

Instance-id arrays for validation: `DOOR_IDS`, `STORAGE_IDS`, `LIGHT_IDS`, `HIDING_IDS`, `PICKUP_IDS`
(`battery_01`..`battery_04`, `ammo_01`, `ammo_02`, `pistol`, `key_study`, `key_front_door`, `crowbar`),
`NOTE_IDS`, `OTHER_IDS` (`piggy_bank`, `window_utility`, `back_door_utility`). Instance ids are otherwise
written as literals (`&"door_cellar"`). A node's name in the house scene equals its instance id.

Point ids (Marker3D names in the house): `player_spawn`, `title_camera`, `nest_point`,
`retreat_point_1..3`, `patrol_<room_id>_<n>`, `stair_top_point` (top of the stairs, just inside
`door_cellar`, in room `cellar_stairs`), `stair_foot_point`, `tool_wall_point`.

**Cues** - one-word broadcast events for scripted sequences, sent with `Game.cue(id)`, received on
`Game.cue_fired`. Anything may listen; only the listed sender fires them.

| Cue id | Sender | Meaning (brief 2.6) |
|---|---|---|
| `s1_stir` | stalker (dormant) | It stirs under the kitchen |
| `s2_started` | stalker (on `bank_smashed`) | t = 0.0; ambience ducks; thunder off |
| `s2_blow_1`, `s2_blow_2` | stalker | t = 2.5, 4.0 |
| `s2_burst` | stalker | t = 5.5: `door_cellar` breaks, kitchen debris appears, `light_kitchen` starts dying |
| `s2_light_burst` | stalker | t = 6.5: `light_kitchen` bursts |
| `s2_emerged` | stalker | t = 7.0: it is loose; ambience duck released |
| `first_search_ended` | stalker | S4 begins; `obj_study` |
| `s6_started`, `s6_stair_pause`, `s6_ended` | stalker | nest return |
| `thunder_incoming`, `thunder_started`, `thunder_ended` | audio_runtime | P1; `thunder_incoming` is 0.3 s before the roll |
| `front_door_opened` | interactables | `door_front` dragged open |

`Balance` (`class_name Balance`, constants only) holds numbers used by more than one package:
`INTERACT_REACH_M = 1.8`, `INTERACT_CONE_DEG = 10.0`, `TAP_MAX_S = 0.3`;
`HEARING_BASE_RADIUS_M = 30.0`, `HOUSE_WIDE_LOUDNESS = 0.85`, `OCCLUSION_SAME_ROOM = 1.0`,
`OCCLUSION_OTHER_ROOM = 0.8`, `OCCLUSION_OTHER_FLOOR = 0.5`, `THUNDER_MASK = 0.5`, `THUNDER_ROLL_S = 4.0`;
`DEATH_WRENCH_S = 0.3`, `DEATH_CUT_S = 0.9`, `DEATH_SILENCE_S = 2.0`, `DEATH_BUTTONS_DELAY_S = 1.5`;
`ESCAPE_FADE_S = 0.5`, `ESCAPE_DOOR_CREAK_S = 4.0`, `ESCAPE_BUTTONS_S = 6.0`;
`KILL_REACH_M = 1.2`, `ATTACK_S = 0.6`; `FLOOR_SPLIT_Y = -1.3` (below = cellar level);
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
var brightness: float = 1.0         # 0.5 - 1.5, consumed by the post shader
var master_volume: float = 1.0      # 0 - 1 linear; applied to AudioServer bus 0
var noise_ring: bool = true
var vibration: bool = true          # P2
func set_value(key: StringName, value: Variant) -> void   # clamps, applies, saves, emits changed
func get_value(key: StringName) -> Variant
func load_settings() -> void
func save_settings() -> void        # ConfigFile at user://settings.cfg
```

### 3.3 `Controls`

```gdscript
signal action_pressed(action: StringName)
signal action_released(action: StringName, held_s: float)
var enabled: bool = true    # Game sets it: true only in state `playing`
var move: Vector2 = Vector2.ZERO   # x: +right, y: +forward. ZERO or unit length (speed is digital)
func set_move(stick: Vector2) -> void        # raw stick -1..1; applies the 15 % dead zone, normalises
func add_look(delta_px: Vector2) -> void     # drag delta in reference pixels (1920-wide canvas units)
func consume_look() -> Vector2               # returns the accumulated delta and clears it
func press(action: StringName) -> void
func release(action: StringName) -> void
func is_held(action: StringName) -> bool
func get_held_time(action: StringName) -> float
func release_all() -> void
```

While `enabled` is false: `move` is ZERO, look is discarded, presses are ignored except `pause`. `press`
on an already-held action is ignored. `process_mode = ALWAYS`. The keyboard fallback calls these same
functions. The player multiplies `consume_look()` by `0.18 * Settings.look_sensitivity` degrees per pixel.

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
`think_dark_zone` (flashlight). Objective lines stay 5 s (`obj_hide`: 3 s), thoughts 3.5 s (the UI times
them).

Death and escape timelines are driven by each listener from `player_died` / `player_escaped` using the
`Balance` constants: player (camera wrench 0-0.3 s, torch off), stalker (shriek + crack), UI (black at 0.9 s;
line at 0.9 + 2.0 s; buttons 1.5 s later), audio (silence at 0.9 s for 2.0 s, then the death drone).

### 3.5 `Level` - world registry and room graph

```gdscript
enum Acoustic { SAME_ROOM, OPEN_PATH, BLOCKED, OTHER_FLOOR }
signal level_ready()
signal level_cleared()
signal player_room_changed(room_id: StringName, previous: StringName)
signal door_state_changed(door: DoorBase, state: StringName)
signal light_state_changed(light: LightBase, state: StringName)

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
func room_at(position: Vector3) -> StringName   # analytic box test; nearest room within 1.0 m; else &""
func floor_at(position: Vector3) -> int         # -1 if position.y < floor_split_y, else 0
func is_room_lit(room_id: StringName) -> bool   # any registered light of that room is `on`
func get_adjacent_rooms(room_id: StringName) -> Array[StringName]
func can_stalker_reach(from_room: StringName, to_room: StringName) -> bool
func get_acoustic(listener_position: Vector3, source_position: Vector3) -> Acoustic
func notify_door_state(door: DoorBase) -> void
func notify_light_state(light: LightBase) -> void
```

The room graph: nodes are room ids; edges come from every `DoorBase` (`room_a`, `room_b`) and every
`RoomOpening`. `can_stalker_reach` = breadth-first search over edges whose door is not `locked` (openings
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
  so every emitted event is a player-caused noise.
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
manifest, group lookup, variation picking, final volume/pitch and noise emission, and works with no
backend at all (headless, or before `audio_runtime` lands). Actual playback is done by a backend scene
that `Sfx` loads at `_ready` if `res://scenes/audio/audio_runtime.tscn` exists and adds as its child.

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
var stream: AudioStream       # filled by the backend on first use; null if the file is missing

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

# autoload/sfx.gd
const MANIFEST_PATH: String = "res://assets/audio/sfx_manifest.json"
const BACKEND_SCENE: String = "res://scenes/audio/audio_runtime.tscn"
const NO_POSITION: Vector3 = Vector3.INF
signal manifest_loaded(clip_count: int)
signal preload_finished()
signal sound_played(group: StringName, clip: SfxClip, position: Vector3, loudness: float)

func has_group(group: StringName) -> bool
func get_groups() -> Array[StringName]
func get_clips(group: StringName) -> Array[SfxClip]
func get_noise_loudness(group: StringName) -> float        # manifest value of the group (0 if unknown)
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
  generation pipeline and are not kept); a missing or broken manifest is a `push_error` and an empty table, never a crash.
  Emit `manifest_loaded`. Then load the backend scene if it exists.
- **Non-repeating variation**: per group a shuffled bag of clip indices; a clip is not reused until the
  bag is empty, and the first clip of a new bag is never the last clip of the old one (groups of 1 excepted).
- Final volume = `clip.volume_db + volume_db`; final pitch = `pitch * (1 + randf_range(-pr, pr))` with
  `pr = clip.pitch_random` (loops: no random pitch).
- `play`: 3D clip + finite position -> positional; 2D clip -> non-positional, position ignored; 3D clip with
  `NO_POSITION` -> non-positional with one warning. `play_on` / `play_loop_on`: the voice follows `target` every
  frame and stops (0.1 s fade) if the target is freed.
- `play_noise`: plays exactly like `play`, then emits a noise event at `position` with
  `loudness < 0 ? clip.noise_loudness : loudness`, `tag = group`. Callers pass `loudness` only where the
  brief gives per-gait values (footsteps: `get_noise_loudness(group) * factor`; creaks: the explicit triple).
- `play_loop` / `play_loop_on`: for clips with `loop == true`; return a handle used with `stop`, `set_volume`,
  `set_pitch`. Handles are unique increasing ints; `-1` means nothing is playing.
- **Missing things never break gameplay**: unknown group -> `push_warning` once per group, return -1, no
  noise unless `loudness >= 0` was passed; missing audio file or no backend -> the noise event and
  `sound_played` are still emitted, return -1. With no backend `preload_all` finishes at once.
- `sound_played` fires for every `play*` call that resolved a clip (tests listen to it).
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
enum Kind { TAP, QUICK_SLOW, HOLD }
signal interacted(actor: PlayerBase, mode: StringName)
signal hold_progressed(ratio: float)
signal availability_changed()
@export var instance_id: StringName = &""
@export var interactable_type: StringName = &""     # one of Ids.TYPES
@export var room_id: StringName = &""              # optional; set by the level
@export var enabled: bool = true
@export var keep_hold_progress: bool = false       # boards keep progress when released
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
@export var room_a: StringName = &""
@export var room_b: StringName = &""
@export_enum("closed", "open", "locked", "broken") var initial_state: String = "closed"
@export var required_key: StringName = &""
func get_state() -> StringName
func set_state(new_state: StringName) -> void       # stores, emits, calls Level.notify_door_state(self)
func is_passable() -> bool                          # open or broken
func blocks_sound() -> bool                         # closed or locked
func can_be_forced() -> bool                        # base: state == closed
func force_open(by: Node3D) -> void                 # the stalker's shove; base: set_state(open)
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
func get_bulb_position() -> Vector3

# ---- scripts/core/hiding_spot_base.gd
class_name HidingSpotBase extends Interactable
signal occupant_changed(occupant: PlayerBase)
signal torn_open()
@export_enum("closet", "locker", "under_bed") var kind: String = "closet"
func get_view_transform() -> Transform3D            # global eye pose inside; -Z looks out (child "ViewAnchor")
func get_peek_transform() -> Transform3D            # global eye pose at full peek (child "PeekAnchor")
func get_exit_position() -> Vector3                 # global floor point (child "ExitPoint")
func get_inspect_position() -> Vector3              # global floor point <= 1.0 m in front (child "InspectPoint")
func get_occupant() -> PlayerBase
func is_occupied() -> bool
func begin_enter(player: PlayerBase) -> void        # spot plays its enter animation + sound/noise
func finish_enter(player: PlayerBase) -> void       # sets the occupant
func begin_exit(player: PlayerBase) -> void
func finish_exit(player: PlayerBase) -> void        # clears the occupant
func begin_peek() -> void
func end_peek() -> void
func set_peek_amount(ratio: float) -> void          # 0 - 1 visual opening
func tear_open() -> void                            # the stalker found the occupant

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
@export var ambience_layers: Dictionary = {}        # loop group (String) -> volume_db (float); from sound.md
func contains_point(point: Vector3) -> bool
func distance_to_point(point: Vector3) -> float
func get_area_m2() -> float
func get_random_point() -> Vector3                  # on the floor, inside a box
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
func get_interaction_target() -> Interactable
func warp_to(position: Vector3, yaw_degrees: float) -> void

# ---- scripts/core/stalker_base.gd
class_name StalkerBase extends CharacterBody3D
signal state_changed(state: StringName, previous: StringName)
signal sub_step_changed(sub_step: StringName)       # &"", listen, inspect
signal heard_noise(event: NoiseEvent, perceived: float)
signal noticed_player(cause: StringName)
signal was_hit(hit_number: int)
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
func force_state(new_state: StringName, data: Dictionary = {}) -> void   # tests / debug
```

`PlayerBase._ready` and `StalkerBase._ready` call `Game.register_*`; `_exit_tree` unregisters.

Default behaviour the base classes must ship with (this is what other packages' tests stand on):

| Class | Working default |
|---|---|
| `Interactable` | registers with `Level`; `interact` emits `interacted`; full hold bookkeeping (`hold_tick` advances by `delta / get_hold_duration`, emits, calls `hold_finished`); `find_for` |
| `DoorBase` | state = `initial_state` in `_ready`; `set_state`, `force_open`, `break_open` change state at once and notify `Level`; doorway position / normal from its own transform |
| `LightBase` | state from `initial_state`; `switch_to` and `burst` change state at once and notify `Level`; `start_dying` waits `delay_s` (pausable) then `burst()`; bulb position = own position |
| `HidingSpotBase` | anchors from the named child markers, else from its own transform (view 0.5 m behind the origin at the kind's eye height, exit 0.7 m in front); `finish_enter` / `finish_exit` set and clear the occupant and emit |
| `HazardZone` | registers; cue activation; `dark_zone` body callbacks; `visual_path` node follows `active` |
| `PlayerBase` | flag dictionary with `flag_changed`; movement state with signal; `enter_hiding` is instant (`begin_enter`, `finish_enter`, state `hiding`, `hiding_entered`), `exit_hiding` the reverse; eye position = origin + up x `eye_height`; `get_camera` = first `Camera3D` descendant; look direction = camera -Z (own -Z without a camera); ratios return 1.0; `set_magazine`, `set_in_dark_zone` store and emit; `add_recoil` does nothing |
| `StalkerBase` | state `dormant`; `set_state` / `force_state` store and emit; `apply_hit` counts, emits `was_hit` and returns true unless the state is `dormant`, `breakout`, `stagger` or `retreat`; head = origin + 1.85 m; `is_deaf` / `is_harmless` derived from the state |

### 3.10 `Main` (`scenes/main.tscn`, `scripts/core/main.gd`)

```
Main (Node)  main.gd                          process_mode ALWAYS
├─ WorldView (SubViewportContainer)           full rect; stretch = true; stretch_shrink = 4;
│   │                                         texture_filter = Nearest; mouse_filter = Ignore; group "world_view"
│   └─ WorldViewport (SubViewport)            audio_listener_enable_3d = true; own_world_3d = false;
│                                             positional_shadow_atlas_size = 1024; msaa_3d / screen_space_aa off;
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
func get_world_viewport() -> SubViewport
func get_level() -> Node
```

`own_world_3d` must stay false: pooled audio players live under the `Sfx` autoload and must share the
level's `World3D`. Flow: `_ready` -> instance HUD / screens if they are not already children and the files
exist -> `await Sfx.preload_all()` -> `Game.go_to_title()`. On `title_requested` and on `run_requested`:
wait one frame (the UI has drawn black), free the old level, `Level.clear()` (the audio backend stops all
world voices on `Level.level_cleared`), instance `LEVEL_SCENE` into `WorldViewport`, await
`Level.level_ready`; for a run call `Game.begin_play()`. If `LEVEL_SCENE` does not exist yet, log one
warning and call `begin_play()` anyway.

### 3.11 `TestCase` (`scripts/test/test_case.gd`)

```gdscript
class_name TestCase extends Node
@export var test_name: String = ""
@export var timeout_s: float = 30.0
func run() -> void                                   # override; a coroutine; call the checks
func check(condition: bool, label: String) -> void
func check_eq(actual: Variant, expected: Variant, label: String) -> void
func check_near(actual: float, expected: float, tolerance: float, label: String) -> void
func wait_s(seconds: float) -> void                  # coroutine; physics-frame based
func wait_frames(count: int) -> void                 # coroutine
func begin_test_run() -> void                        # Game.start_run() + Game.begin_play()
func is_headless() -> bool                           # DisplayServer.get_name() == "headless"
```

In `_ready`: if headless, `await run()`, print `TEST PASS: <test_name>` or one `TEST FAIL: <label>` line per
failed check, and `get_tree().quit(0 or 1)`; a watchdog fails the test after `timeout_s`. If not headless
(opened in Xogot or on desktop) it does not quit: the same scene is an interactive sandbox for the owner.

Standard commands (P = `projects/not-a-sound`):

```
godot --headless --path P --import
godot --headless --path P res://scenes/test/test_<package_id>.tscn     # exit code 0 and "TEST PASS"
gdformat --check P && gdlint P
```

A run also fails if its output contains `SCRIPT ERROR`, `Parse Error` or `ERROR:` - so expected failure
paths use `push_warning`, and `push_error` is kept for real faults. Noise events exist only in state
`playing`: a test calls `begin_test_run()` before it checks any noise.

---

## 4. Audio architecture

### 4.1 Who owns what

`sound.md` + manifest: bus names and layout, effect values, reverb presets and which room uses which,
occlusion filter values, fade times, every group name, per-room ambience layers, tension groups, heartbeat
and thunder groups. This file: the mechanisms. The mapping from mechanism to sound.md names is a set of
exported properties on the root of `scenes/audio/audio_runtime.tscn`, filled in once from sound.md:

| Export on `AudioRuntime` | Role |
|---|---|
| `world_bus: StringName` | Parent bus all diegetic world sound passes through (hiding muffle, death silence act here) |
| `ambience_bus: StringName` | Ambience beds (ducked in S2) |
| `tension_bus: StringName` | Tension drones and heartbeat |
| `unpaused_buses: Array[StringName]` | Buses whose voices keep playing while the tree is paused (UI) |
| `wall_bus`, `floor_bus: StringName` | Optional dedicated occlusion buses (4.5). Empty = twin buses are created at runtime |
| `wall_cutoff_hz`, `wall_gain_db`, `floor_cutoff_hz`, `floor_gain_db`, `open_path_gain_db: float` | Occlusion values |
| `hidden_cutoff_hz`, `peek_cutoff_hz`, `muffle_fade_s: float` | Hiding muffle values |
| `ambience_fade_s`, `s2_duck_db`, `s2_duck_fade_s: float` | Ambience behaviour |
| `tension_groups: Dictionary` | tension level (0, 1, 2) -> loop group |
| `tension_levels: Dictionary` | stalker state -> tension level; default below |

`default_bus_layout.tres` is produced by `scenes/tools/build_bus_layout.tscn`: it builds the layout in
`AudioServer` from a table transcribed from sound.md (`add_bus`, `set_bus_name`, `set_bus_send`,
`set_bus_volume_db`, `add_bus_effect`), then saves `AudioServer.generate_bus_layout()` with `ResourceSaver`.

### 4.2 The path of one sound

`Sfx.play_noise(group, pos, source)` -> `Sfx` picks the variation, computes volume and pitch, emits
`sound_played` -> `backend.start_voice(clip, ...)` takes a pooled player, sets stream / bus / volume / pitch /
max distance, classifies occlusion, plays -> `Sfx` emits the noise event -> stalker `Senses` and the HUD
noise ring receive it in the same frame.

### 4.3 Voices and pools (`audio_runtime.tscn`, real nodes)

```
AudioRuntime (Node) audio_runtime.gd [SfxBackend]     process_mode ALWAYS
├─ Shots3D (Node, PAUSABLE)      16 x AudioStreamPlayer3D   one-shots, positional
├─ Shots2D (Node, PAUSABLE)       6 x AudioStreamPlayer     one-shots, non-positional
├─ Loops3D (Node, PAUSABLE)      10 x AudioStreamPlayer3D   loops (emitters, stalker breath)
├─ Loops2D (Node, PAUSABLE)      12 x AudioStreamPlayer     loops (ambience, tension, breathing)
├─ Unpaused (Node, ALWAYS)        4 x AudioStreamPlayer     voices on `unpaused_buses`
└─ Director (Node) audio_director.gd
    ├─ Ambience (Node) ambience_layers.gd
    ├─ Tension (Node) tension_layer.gd
    ├─ Heartbeat (Node) heartbeat.gd
    └─ Thunder (Node) thunder.gd
```

- Each pooled 3D player: `area_mask = 32`, `attenuation_model = Inverse Distance`, `max_polyphony = 1`,
  doppler off. Per play: `stream`, `bus = clip.bus`, `volume_db`, `pitch_scale`,
  `max_distance = clip.max_distance`, `unit_size = clamp(clip.max_distance / 4.0, 1.0, 10.0)` unless
  sound.md gives another rule.
- Stealing when a pool is full: the oldest voice in that pool. Loops are never stolen; a loop that finds
  its pool full is refused with a warning (returns -1).
- On `Level.level_cleared`: stop every voice in `Shots3D`, `Shots2D` and `Loops3D` at once. `Loops2D`
  voices belong to the Director and follow the game state.
- Streams: `load(clip.file)` on first use if `ResourceLoader.exists`, cached in `clip.stream`.
  `AudioStreamOggVorbis.loop = true` / `AudioStreamWAV.loop_mode = LOOP_FORWARD` is set in code when
  `clip.loop`. `preload_clips` loads 8 clips per frame.
- Fades are done by `SfxVoice` in `_process` (linear in dB, floor -60 dB), not with Tween nodes.
- Unknown bus in the manifest: `Master` + one warning.

### 4.4 Room reverb zones

Each room has one `RoomVolume` (an `Area3D` on layer `rooms`). The level sets its built-in audio properties
from sound.md's room table: `reverb_bus_enabled = true`, `reverb_bus_name` (one of the reverb buses in
sound.md), `reverb_bus_amount`, `reverb_bus_uniformity`. Godot then sends part of every
`AudioStreamPlayer3D` whose **source position** lies inside the area to that reverb bus - no code per
sound. A sound made in the bathroom carries bathroom reverb wherever the listener stands. Where volumes
overlap, give the smaller room a higher `Area3D.priority`. Non-positional (2D) clips get no room reverb,
so player-made world sounds should be `spatial: "3d"` in the manifest (request to the Sound Director);
body and UI sounds are 2D. Performance request to sound.md: at most 3 reverb buses.

### 4.5 Sounds behind closed doors, walls and floors

Occlusion is decided on the room graph, not by raycasts (stable, no flicker, cheap):
`Level.get_acoustic(listener_position, source_position)` with the listener = the current camera position.

| Class | Meaning | What the backend does to the voice |
|---|---|---|
| `SAME_ROOM` | same room | plays on `clip.bus`; reverb send active |
| `OPEN_PATH` | another room on the same floor reachable through at most 3 open doors / openings, or the directly connected room up / down the open stairwell | `clip.bus`, volume + `open_path_gain_db`; reverb send active |
| `BLOCKED` | walls or a closed / locked door in between | plays on the **wall** bus; `area_mask = 0` (dry) |
| `OTHER_FLOOR` | other level, not directly connected | plays on the **floor** bus; `area_mask = 0` |

Wall / floor buses: if `wall_bus` / `floor_bus` are set, occluded voices use those two shared buses.
If they are empty the backend creates, at startup, for every bus `B` that any 3D clip in the manifest uses,
two twin buses named `B.wall` and `B.floor`, each with one `AudioEffectLowPassFilter` (`cutoff_hz` and bus
volume from the exports) and `send = B`, so the category's own volume and effects still apply.
Classification happens when a voice starts, again every 0.25 s for voices still playing, and immediately
for all voices on `Level.door_state_changed` and `Level.player_room_changed`. 2D clips are never occluded.
This is what makes the stalker's footsteps dull behind a closed door, open up when the door swings, and
thump through the ceiling when the player is in the cellar.

### 4.6 Hiding muffle, ducking, silence

`Director` owns one `AudioEffectLowPassFilter` on `world_bus` (uses the first one already on the bus, else
adds one at startup with `cutoff_hz = 20500`). It moves `cutoff_hz` over `muffle_fade_s`:
`hidden_cutoff_hz` after `player.hiding_entered`, `peek_cutoff_hz` while `PFLAG_PEEKING`, 20500 after
`hiding_exited`. The stalker's breath at the slats must not be muffled: its group sits on a bus outside
`world_bus` (sound.md). S2: on cue `s2_started` the `ambience_bus` volume goes to `s2_duck_db` within
`s2_duck_fade_s` (0.3 s) and returns on `s2_emerged`. Death: at `DEATH_CUT_S` after `player_died`,
`stop_all_voices(0.0)` and mute everything for `DEATH_SILENCE_S`, then start the death drone (sound.md).
Escape: world voices fade out over `ESCAPE_FADE_S`, the exterior rain layer goes to full; at
`ESCAPE_DOOR_CREAK_S` the door-creak clip plays.

### 4.7 How footsteps find the floor surface

Player and stalker both call `SurfaceProbe.probe(get_world_3d().direct_space_state, feet_position)` in
`_physics_process` at the moment a step lands. Floors are `FloorSurface` bodies carrying `surface_id`; a
rug is its own thin `FloorSurface` (`carpet`) lying on the wood floor, so the ray hits it first; the stair
ramp is a `FloorSurface` with `stairs`; an active `debris_patch` zone overrides the surface with `debris`;
`creaky_board` / `creaky_tread` zones are reported as the hazard. The group played is
`sfxp_footstep` + surface id (pattern `footstep_wood`; exact prefixes from sound.md).

### 4.8 Ambience system (`ambience_layers.gd`)

Three sources, all with `noise_loudness` 0:

1. **Room layers** (2D loops): every `RoomVolume` carries `ambience_layers` (group -> dB) from sound.md's room
   table, e.g. the room tone plus rain at a room-specific level. On `Level.player_room_changed` the layer
   set of the new room becomes the target: layers in both keep playing and glide to the new dB, new ones
   fade in, others fade out and stop, all over `ambience_fade_s`. Layers play on `ambience_bus`.
2. **Positional emitters** (3D): `SfxEmitter3D` nodes placed in the house (fridge, tap, water heater,
   shutter, chimney, furnace, drip, rain on the utility window). They are occluded and reverberated like any
   voice, which is how the furnace works as a beacon and the fridge fades behind a closed door.
3. **Random one-shots** (P1): every 20-50 s while the tension level is 0, a house-settling group
   (sound.md) plays at a random point of a room adjacent to the player's.

Game states: `title` -> layers of the room the title camera is in; `reading` -> keeps playing;
`paused` -> pauses with the tree; `dead` / `escaped` -> 4.6.

### 4.9 Tension layer and heartbeat

`tension_layer.gd` listens to `Game.stalker_state_changed` and maps the state to a level through
`tension_levels` (default: 0 = `dormant`, `breakout`, `patrol`, `stagger`, `retreat`; 1 = `investigate`,
`search`; 2 = `chase`, `attack`). Each level > 0 has one 2D loop group in `tension_groups` on
`tension_bus`; changing level crossfades (times from sound.md). Level 0 is silence. No music: these are
drones from the sound-effect pipeline. `heartbeat.gd` runs only while `Game.player.is_hiding()`: it
retriggers the heartbeat group every `60 / bpm` s with `bpm = lerp(140, 70, clamp((d - 1) / 9, 0, 1))`,
`d` = distance to `Game.stalker`; louder while `PFLAG_HOLDING_BREATH` (sound.md). P2: with
`Settings.vibration` and `d < 6`, `Input.vibrate_handheld(30)` on each beat.

### 4.10 Thunder (P1, `thunder.gd`)

Every 45-80 s while `playing`, never between `s2_started` and `s2_emerged`: `Game.cue(thunder_incoming)`,
0.3 s later play the thunder group, `Game.cue(thunder_started)`,
`NoiseBus.set_mask(Balance.THUNDER_MASK, Balance.THUNDER_ROLL_S)`, then `Game.cue(thunder_ended)`.

### 4.11 `SfxEmitter3D` (level-placed sound source)

```gdscript
class_name SfxEmitter3D extends Node3D
@export var sfx_group: StringName = &""
@export_enum("loop", "interval") var mode: String = "loop"
@export var interval_min_s: float = 2.0
@export var interval_max_s: float = 5.0
@export var volume_db: float = 0.0
@export var autostart: bool = true
@export var stop_on_cue: StringName = &""
func start() -> void
func stop(fade_out_s: float = 0.5) -> void
```

A loop emitter holds a voice only while the listener is within the clip's `max_distance` + 2 m (checked
twice a second, 0.5 s fades), so the house can contain more emitters than the pool has loop players.

### 4.12 Who plays which sound (no beat missed)

| Events (brief 6.3 and 6.1) | Package | Call |
|---|---|---|
| Player footsteps x 6 surfaces x 3 gaits, creaky board / tread, stance change, winded panting, breathing in hiding, held breath, exhale, gasp, flashlight click / dying / gutter / buzz, battery swap | player | `play_noise` (loudness passed for footsteps and creaks) |
| Pistol draw, holster, shot, dry fire, reload, shell casing | gun | `play_noise` |
| Door quick / slow open and close, locked rattle, unlock, drawer and cabinet quick / slow, light switch, bulb flicker and pop, pickups (generic, key jingle, crowbar scrape), note paper, window rattle, hiding spot enter / exit / peek per kind, bank smash, pry begin, board free, deadbolt, front door drag, padlock skitter, door shoved by the stalker (bang), hiding spot torn open | interactables | `play_noise` (stalker-caused ones use groups whose loudness is 0) |
| Stalker footsteps per surface, stair treads, throat clicks, sniff, breath loops (dormant, investigate, at the slats), hiss, hand drag, shriek, attack crack, stagger scream, S1 thump / drag, S2 blows and burst | stalker | `play` / `play_on` / `play_loop_on` |
| Room layers, emitters, house settling, thunder, tension drones, heartbeat, death drone, escape rain and door creak | audio_runtime | internal |
| Button taps, screen open / close | visuals_ui | `play` (2D, on an unpaused bus) |

### 4.13 Audit (`scenes/tools/audit_sfx.tscn`)

Headless tool. (1) Manifest: unique ids, required fields and ranges, `file` path matches
`res://assets/audio/sfx/<category>/<id>.(wav|ogg)`, `.ogg` iff `loop`, bus exists in the bus layout, audio
file exists. (2) Hooks: instantiates every `.tscn` under `res://scenes/` (not `test/`, not `tools/`) without
adding it to the tree, walks all nodes, reads every property named `sfx_*` (must be empty or a manifest
group) and `sfxp_*` (prefix + each of the 6 surface ids must be a group). (3) Reports manifest groups that
no hook references. Prints a table; exit code 1 on any error when run with `-- --strict`.

---

## 5. Components

### 5.1 Player (`scenes/player/player.tscn`)

```
Player (CharacterBody3D) player.gd [PlayerBase]    layer 4, mask 11; group "player"
├─ Body (CollisionShape3D)        CapsuleShape3D r 0.30, h 1.75 (1.10 crouched), centre at h / 2
├─ Headroom (ShapeCast3D)         sphere r 0.28 cast from y 0.82 to y 1.47, mask 3: blocks standing up
├─ Head (Node3D)                  y = eye height (1.60 / 0.95); pitch here, yaw on Player
│   └─ Camera (Camera3D)          current; near 0.05; far and fov from level_art.md
│       ├─ Flashlight (SpotLight3D) flashlight.gd     the only shadow caster
│       └─ WeaponMount (Node3D)   pistol.tscn is instanced here at integration (section 11)
├─ Movement (Node) player_movement.gd
├─ Footsteps (Node) player_footsteps.gd
├─ Interaction (Node) player_interaction.gd
├─ Hiding (Node) player_hiding.gd
├─ Breath (Node) player_breath.gd
└─ Death (Node) player_death.gd
```

`player.gd` applies look (yaw unlimited, pitch +/-75, limits replaced while hiding), owns the flag
dictionary, and forwards. Components talk to each other only through `PlayerBase` signals / getters.
All brief 5.1-5.3 and 7 numbers are exports on the component that uses them.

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
plays its rustle (0.02). Winded: 4 panting noises, one per second.

**Footsteps**: accumulate horizontal distance while on the floor; every stride (1.0 / 1.5 / 0.7 m) probe
the surface, `Sfx.play_noise(prefix + surface, feet, self, walk_loudness * factor)` with factor
1.0 / 2.4 / 0.3, then emit `stepped`. If the probe reports a hazard: also
`Sfx.play_noise(sfx_creak_board or sfx_creak_tread, feet, hazard, triple[gait])` with the brief's triples
(0.08 / 0.30 / 0.45 and 0.10 / 0.32 / 0.50); one creak per zone per 0.5 s.

**Signals other packages rely on**: everything in `PlayerBase`. Tutorial requests from the player:
`tut_sprint` (first sprint), `tut_door` / `tut_hide` (first time such a target is acquired), `tut_peek`
(first `hiding_entered`), `tut_battery_swap` (first time charge < 20 % with a spare).

### 5.2 Interaction (`player_interaction.gd`)

Targeting, at 15 Hz in the physics frame, only while `playing`, not hiding, not `busy`:

1. Ray from the camera along its forward, 1.8 m, mask 19. If the collider resolves through
   `Interactable.find_for(collider)` to an interactable with `can_interact(player)` -> target.
2. Otherwise: of all `Level.get_interactables()` with `can_interact`, focus position within 1.8 m of the
   camera and within 10 deg of its forward, take the smallest angle whose line of sight is clear (ray to
   the focus position, mask 19, hits nothing or hits a collider of that same interactable).
3. Emit `interaction_target_changed` on change (null when none).

INTERACT button (from `Controls` action `interact`), by `target.get_kind(player)`:

| Kind | On press | While held | On release |
|---|---|---|---|
| `TAP` | `interact(player, quick)` at once | - | - |
| `QUICK_SLOW` | start timing | at 0.3 s: `interact(player, slow)` (once) | before 0.3 s: `interact(player, quick)`. While sprinting the press itself fires `quick` |
| `HOLD` | `hold_begin`; set `busy`; cancel sprint | `hold_tick(player, delta)` each physics frame; emit `hold_progress_changed` | `hold_end` if not finished; clear `busy`. Also ends if the target is lost or `can_interact` turns false |

### 5.3 Flashlight (`flashlight.gd`, on the `SpotLight3D`)

State: `charge_s` (0-150), `wanted_on`, `swapping`. The light shines (`PFLAG_FLASHLIGHT_ON`) only if
`wanted_on and charge_s > 0 and not swapping and not in dark zone and not hiding`.

| Behaviour | Implementation |
|---|---|
| Toggle | `flashlight` released before 0.5 s -> flip `wanted_on`; click sound + noise 0.04 (also when empty) |
| Swap | `flashlight` held 0.5 s with a spare: `swapping` 2.0 s (light off, noise 0.10), then `Inventory.remove_item(battery)`, `charge_s = 150` |
| Drain | only while shining; emits `battery_changed` on every 1 % step and on spare changes |
| Low (< 20 %) | `light_energy` x 0.55; random dropouts 0.1-0.3 s every 2-5 s |
| Empty | dying click (0.04), `wanted_on = false` |
| Stalker near | `Game.stalker` within 7 m, same `Level.floor_at`: energy flickers around 70 % (noise function, ~12 Hz) and the buzz loop plays; not a noise event |
| Dark zone | on `dark_zone_changed(true)` while shining: gutter 0.6 s then off, `Game.show_thought(think_dark_zone)` the first time; pressing the button inside: click + 0.15 s glimmer at 20 % energy; no drain. On `false`: relight if `wanted_on` |
| Hiding | forced off on `enter_hiding`; `wanted_on = false` (stays off on exit) |
| Death | off at once |

Light values (range 12 m, cone, colour, energy, shadow on) from level_art.md; exported.

### 5.4 Hiding and breath (`player_hiding.gd`, `player_breath.gd`)

`enter_hiding(spot)` (called by the spot's `interact`): reject if already hiding or `busy`. Sequence:
state `hiding`; flashlight and pistol forced off; body collision off (`collision_layer = 0`,
`collision_mask = 0`); `spot.begin_enter(self)`; over the kind's `enter_s` move the whole player to
`spot.get_view_transform()` (origin minus eye height) and the head to the kind's eye height; then
`spot.finish_enter(self)` and emit `hiding_entered`. Look is clamped around the view direction to the
kind's yaw / pitch limits. `exit_hide` action: `spot.begin_exit(self)`, move to `get_exit_position()` over
`exit_s`, restore collision, `spot.finish_exit(self)`, emit `hiding_exited`.

Peek (`peek` held): `PFLAG_PEEKING`; `spot.begin_peek()`; over 0.3 s blend the eye pose toward
`get_peek_transform()`, widen the yaw limit, drive `spot.set_peek_amount`; release reverses in 0.2 s and
calls `spot.end_peek()`.

Breath (`hold_breath` held, only while hiding): capacity 7.0 s; refill starts 0.5 s after release, empty to
full in 4.0 s; at 0: gasp (`Sfx.play_noise(sfx_gasp, eye, spot)` loudness 0.35), emit `gasped(spot)`, 2.0 s
lockout. `PFLAG_HOLDING_BREATH` while held; `breath_changed` every frame it changes. Sounds: breathing loop
while hiding and not holding, pressure tone rising below 40 % breath, shaky exhale on release.

### 5.5 Gun (`scenes/gun/pistol.tscn`, package `gun`)

```
Pistol (Node3D) pistol.gd
├─ Model (Node3D)            box-built pistol, hidden when holstered
├─ Muzzle (Marker3D)
└─ MuzzleFlash (OmniLight3D) muzzle_flash.gd    range 8 m, no shadow, on for 0.08 s
```

It finds its player with `Game.player` and never names a player class. Magazine count lives here and is
mirrored with `player.set_magazine`. Internal states:

| State | Enters when | Leaves |
|---|---|---|
| `absent` | start | `Inventory.item_added(pistol)` -> `holstered`, magazine = 2 |
| `holstered` | | `pistol` pressed and allowed -> `drawing` (0.4 s, noise 0.05) -> `ready`; sets `PFLAG_PISTOL_DRAWN` |
| `ready` | | `fire` -> shot or dry click, then `cooldown` 0.6 s; `reload` with reserve > 0 and magazine < 4 -> `reloading`; `pistol` -> `holstering` (0.3 s) |
| `reloading` | | 2.2 s, `PFLAG_RELOADING`, noise 0.25; then move rounds from `Inventory` `ammo`; cancelled by sprint or hiding |

Not allowed (brief 5.4): while `hiding` (auto-holster instantly, no sound), `sprint`, `reloading`,
`Game.state != playing`. Shot: `Sfx.play_noise(sfx_shot, muzzle, player)` (1.0); muzzle flash; `player.add_recoil(3.0, 0.3)`;
casing sound 0.5 s later at the feet (0.06). Hit test: for each of `Game.stalker.get_aim_points()` - within
18 m, angle to the camera forward <= 4 deg, ray camera -> point with mask 3 hits nothing - then
`Game.stalker.apply_hit(camera_position)` once. Empty magazine: dry click (0.10).

### 5.6 Doors and other interactables (package `interactables`)

Scene conventions the level relies on:

| Scene | Origin and axes | Children the contract uses |
|---|---|---|
| `door.tscn`, `cellar_door.tscn`, `front_door.tscn` | centre of the doorway on the floor; opening spans local x -0.45..+0.45, 2.05 m high; +Z = `room_a` side, -Z = `room_b` side; hinge at x = -0.45 | `Hinge/Leaf` (`AnimatableBody3D`, box 0.9 x 2.05 x 0.05), `Focus` (handle, y 1.0) |
| `drawer.tscn` | centre of the drawer front, closed; slides 0.35 m along local -Z | `Slide/Contents` (Marker3D), front collider on layer 16 |
| `cabinet.tscn` | centre of the cabinet door, closed; hinged | `Hinge`, `Contents` |
| `pickup_*.tscn`, `note.tscn`, `piggy_bank.tscn` | resting point of the object | collider on layer 16 |
| `light_switch.tscn` | on the wall at 1.3 m, -Z out of the wall | export `bulb_path: NodePath` to a `ceiling_bulb.tscn` instance |
| `ceiling_bulb.tscn` | ceiling attachment point | `Light` (OmniLight3D, no shadow), `Glass` (mesh) |
| `hiding_*.tscn` | floor centre of the front face; -Z points out into the room; the shell (static body, layer 1, solid) occupies +Z | `ViewAnchor`, `PeekAnchor`, `ExitPoint` (0, 0, -0.7), `InspectPoint` (0, 0, -0.8) |
| `inspect_*.tscn` | on the prop | collider on layer 16 |

**Door** (`QUICK_SLOW`). States `closed`, `open`, `locked`, `broken`; internal `moving` flag.

| Action | Time | Sound group hook / noise | Result |
|---|---|---|---|
| `interact(quick)` on `closed` | 0.35 s | `sfx_open_quick` 0.45 | `open` |
| `interact(slow)` on `closed` | 1.8 s, completes on its own | `sfx_open_slow` 0.10 | `open` |
| `interact(quick)` on `open` | 0.35 s | `sfx_close_quick` 0.55 (slam at the end) | `closed` |
| `interact(slow)` on `open` | 1.8 s | `sfx_close_slow` 0.10 | `closed` |
| any on `locked`, key not held | - | `sfx_locked` 0.30 + thought line | - |
| any on `locked`, `required_key` held | 1.0 s | `sfx_unlock` 0.15 | `closed`; `Game.set_flag(study_unlocked)` for `door_study` |
| `force_open(by)` (stalker) | 0.3 s swing | `sfx_shoved` (loudness 0) | `open` |

The leaf swings away from whoever opens it (sign of the opener's side along the doorway normal). Leaf
collision: layer 2 only while `closed` / `locked` (it blocks bodies, sight and bullets); layer 16 while
moving or `open` (the interact ray can still hit it to close it, nothing collides with it); 0 when `broken`.
A door is not interactable while `moving`. Prompts: `open` / `close` / `unlock`.

**CellarDoor**: starts `locked` (padlocked): interact -> rattle 0.30 + `think_cellar_padlock`; never
unlockable. On cue `s2_blow_1` / `s2_blow_2` it shakes; on `s2_burst` -> `break_open()` (leaf hidden or
thrown, padlock skitter sound, state `broken`).

**FrontDoor** (`HOLD`, `keep_hold_progress = true`). Steps in order, each a hold:

| Step | Needs | Duration | Noise | On finish |
|---|---|---|---|---|
| Board 3, 2, 1 | `crowbar` (else tap -> `think_boards`) | 3.0 s each | 0.50 every time `hold_begin` is called; 0.90 when the board comes free | `Game.set_flag(boards_left, n - 1)`; board mesh falls |
| Deadbolt | `key_front_door` (else `think_deadbolt`) | 1.5 s | 0.20 | `deadbolt_unlocked` |
| Drag open | - | 2.0 s | 0.50 | state `open`; `Game.cue(front_door_opened)` |

`get_kind` returns `TAP` while the current step's requirement is missing (the tap shows the thought line)
and `HOLD` otherwise. First interaction of a run also calls `Game.show_objective(obj_front_door)`.
`can_be_forced()` is always false. An `ExitTrigger` (`Area3D`, mask 4) on the threshold calls `Game.escape()` when the player body
enters it and the door is `open`. Prompts `pry` / `unlock` / `drag_open`.

**Storage** (`QUICK_SLOW`; drawer or cabinet): quick 0.25 s (0.30), slow 1.2 s (0.06), same gestures
close it. A `Pickup` with `container_id` set to the storage's id is hidden and not interactable while the
storage is closed; at `_ready` the storage re-parents it under `Contents` (keeping its global transform) so
it moves with the drawer.

**Pickup** (`TAP`): `item_id`, `amount`, `container_id`. `interact` -> `Inventory.add_item`; if added:
sound + noise (generic 0.03, key 0.06, crowbar 0.25), then `queue_free`. `key_study` has
`container_id = piggy_bank`: hidden and unavailable until the bank breaks, then shown at the bank's
`DropPoint` marker on the floor. **Note** (`TAP`): paper sound (0.03),
`Game.open_note(instance_id)`, then hides itself.

**LightSwitch + CeilingBulb**: `interact` flips `off` <-> `on` (click 0.05) unless `burst`. `on` enables the
bulb light; `start_dying(delay)` flickers the bulb (random energy, flicker sound) and then `burst()`: pop
sound at the bulb, light off, glass mesh swapped, state `burst` forever. Every change calls
`Level.notify_light_state(self)`.

**HidingSpot** (`TAP`, prompt `hide`): `interact` -> `actor.enter_hiding(self)`. `begin_enter` /
`begin_exit` animate the door (closet, locker) over the kind's time and play the kind's sound with noise
0.15 / 0.30 / 0.05; `begin_peek` plays the peek sound (0.04); `set_peek_amount` opens the door up to 15 deg
(under_bed: nothing visual); `tear_open` flings it open with its sound. Not interactable while occupied.
The closet and locker front are thin slat boxes so the view from inside is really through slats.

**Breakable** (`piggy_bank`, `HOLD` 0.8 s, prompt `smash`): on finish: `Sfx.play_noise(sfx_smash, ...)`
(1.0), swap to shards, reveal every pickup whose `container_id` is its id at `DropPoint`,
`Game.set_flag(bank_smashed)`.

**InspectProp** (`TAP`, prompt `look`): `Game.show_thought(thought_id)`; optional `sfx_inspect` with noise
(window rattle 0.20).

### 5.7 Stalker (`scenes/stalker/stalker.tscn`, package `stalker`)

```
Stalker (CharacterBody3D) stalker.gd [StalkerBase]   layer 8, mask 0; group "stalker"
├─ Body (CollisionShape3D)      CapsuleShape3D r 0.35, h 2.0
├─ Visual (Node3D) stalker_visual.gd     box / prism limbs (torso, head, 2 long arms, 2 legs); poses by state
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

**Senses** (signals to the Brain: `noise_heard(event, perceived, clear)`, `player_noticed(cause)`).

- Hearing: on `NoiseBus.noise_emitted`, unless `is_deaf()`: `p = NoiseBus.perceived(event, global_position,
  hearing_multiplier[menace])`; if `p > 0`: `clear = p >= 0.5 or event.loudness >= 0.5`; emit.
- Sight, 10 Hz: skip if the player is hiding or the state is deaf / `chase` / `attack`. Range = 14 m if
  `PFLAG_FLASHLIGHT_ON`, else 9 m if `Level.is_room_lit(Level.player_room)`, else 3.0 m standing / 1.5 m
  crouched. Sensed when within range, within 60 deg of its facing, and a ray Head -> player eye (mask 3)
  hits nothing. A notice timer accumulates while sensed and resets when not; threshold 0.5 s (<= 5 m) or
  1.0 s, halved in `investigate` / `search`.
- Beam: flashlight on, distance <= 10 m, angle between the player's look direction and the direction to its
  chest <= 12 deg, clear ray: notice after 0.3 s whatever it faces.
- Cause on notice: `saw_light` if the flashlight is on, the room is lit or the beam rule fired; else `heard`
  if its current `investigate` / `search` was started by a noise; else `saw_close`.
- Keeps `last_los_time_s`, `last_seen_position`, `last_heard_position` for the Brain.
- Bulbs, 4 Hz, not while `dormant`: every `Level.get_lights()` light that `is_on()`, not `is_dying()`, on its
  floor and with bulb within 4 m -> `start_dying(1.5)`.

**Locomotion** (`move_to(target: Vector3, speed: float) -> void`, `stop() -> void`, signals `arrived`,
`unreachable`, `door_shoved(door: DoorBase)`): section 6.

**Brain**: `change_state(id: StringName, data: Dictionary = {}) -> void`; states extend
`StalkerState` (`enter(data)`, `exit()`, `tick(delta)`, `on_noise(event, perceived, clear)`,
`on_noticed(cause)`, `on_hit() -> bool`). Transitions (numbers: brief 6.1-6.7):

| State | Does | Leaves to |
|---|---|---|
| `dormant` | stays at `nest_point`; breath loop at `door_cellar`; on a noise >= 0.30 (cooldown 10 s) or `note_closed(note_01)` (forced once): thump + hasp rattle at `door_cellar`, `Game.cue(s1_stir)` | `breakout` on `flag_changed(bank_smashed)` |
| `breakout` | timeline S2 with cues `s2_started` (0.0), `s2_blow_1` (2.5), `s2_blow_2` (4.0), `s2_burst` (5.5, also `light_kitchen.start_dying(1.0)`), `Game.show_objective(obj_hide)` (6.0), `s2_light_burst` (6.5), then at 7.0: first inhale, `set_menace(1)`, `set_flag(stalker_released)`, `s2_emerged`. It never warps: during 0.0-2.3 s it travels the nav path from `nest_point` to `stair_top_point` at whatever speed that needs, with its footstep sounds off (nobody can see or hear it), and stands there for the blows | `investigate` toward the bank position at 2.6 m/s |
| `patrol` | walks to patrol points chosen by the menace rules of 6.5 (territory, "staying close", S4 breathing room, study points only if `Level.can_stalker_reach`); pauses to listen; throat clicks every 4-8 s | faint noise: sub-step `listen` 2.0 s facing it, a second heard noise within 6 s -> `investigate`; clear noise -> `investigate`; light switched on (lure, not under a nest order) -> `investigate {lure}`; notice -> `chase` |
| `investigate` | walks to the target (noise position + offset up to `(1 - perceived) * 2.0` m kept inside the noise's room; quiet / alert / chase speed by loudness) | arrive -> `search` (lure: burst that bulb, `search {duration 8, inspections 0}`); new noise re-targets; notice -> `chase` |
| `search` | in the room of the trail: new random room point every 3-5 s; inspects up to N hiding spots of that room nearest first (sub-step `inspect`, stand at `get_inspect_position()`, face the spot, T s); S3 forces the player's spot the first time and calls `Game.request_tutorial(tut_hold_breath)`; "saw you go in" (LOS within 1.5 s before `hiding_entered`, or within 3 m): walk to the spot, 1.0 s, `tear_open()`, kill `saw_hiding`; found meter (1.0 s not holding breath while inspected -> `heard_breath`); `gasped` in the same room -> kill `heard_breath`, elsewhere -> ordinary noise and that spot is inspected first; peek rule (6 m, LOS, facing within 60 deg, 0.7 s) -> `saw_hiding` | timer -> `patrol` (first time: `Game.cue(first_search_ended)`, `show_objective(obj_study)`); noise re-targets and restarts the timer on arrival; notice -> `chase` |
| `chase` | shriek on entry; runs at the player, re-targeting 4 times a second; heard noises refresh the last known position | within 1.2 m and same floor -> `attack`; no LOS for 3.0 s -> go to the last known position then `search`; hit -> `stagger` |
| `attack` | 0.6 s grab | end -> `Game.kill_player(cause)`; hit inside the 0.6 s -> `stagger` |
| `stagger` | 2.5 s, deaf, harmless | `retreat` |
| `retreat` | 5.5 m/s to the retreat point farthest from the player; stays for 25 / 20 / 15 / 10 s by hit number; deaf, harmless, hits wasted | `patrol`, or `investigate` of the last heard noise at menace 3 |

Killing a hidden player first calls `spot.tear_open()`. `apply_hit` returns false in `dormant`, `breakout`,
`stagger`, `retreat`. Nest return (S6): the Brain listens to `Inventory.item_added(crowbar)` once, stores a
pending order and runs it per brief 2.6 (`s6_started`, walk to `stair_top_point`, never before 6 s after the
pickup, `s6_stair_pause` 3 s, descend, `nest_point`, `search` 12 s within 3.5 m, `s6_ended`,
`set_flag(nest_return_done)`); while under the order it ignores lures; a heard noise diverts it and the
order resumes afterwards. Outside the order it enters the cellar only when investigating or chasing.

**Audio**: its own stride counter (stride 0.9 m walking, 1.4 m running) -> `SurfaceProbe` ->
`Sfx.play(sfxp_footstep + surface, feet)`; creaky hazards add their creak; loops with `play_loop_on(self)` for
breathing by state; one-shots for clicks, sniff, hiss, shriek, scream. All groups have loudness 0.

### 5.8 HUD, touch and screens (package `visuals_ui`)

`hud.tscn` (Control, full rect, `mouse_filter = Ignore`): `Reticle`, `Prompt`, `StatusPanel`, `TextLines`,
`TouchControls`. It reads only `Game`, `Game.player` (PlayerBase), `Inventory`, `NoiseBus`, `Settings`,
`Controls`. Visibility rules are brief 9.1.

`touch_controls.tscn`: one `Control` that handles `InputEventScreenTouch` / `InputEventScreenDrag` in
`_input` and ignores mouse events. Each finger index gets a role when it lands: a `TouchButton` if inside
one (circle hit test, radius = size / 2 + 12 px); else the stick if in the left zone; else look. Stick:
floating base at the landing point, `Controls.set_move(Vector2(offset.x, -offset.y) / 120)` (dragging up
= forward), ZERO on release. Look: `Controls.add_look(relative)`.
A finger that landed on a button and has moved more than 12 px also feeds look. Buttons call
`Controls.press` / `release` with their action. Coordinates are canvas units; convert the brief's 1920-wide
positions by anchoring right-hand buttons to the right edge (x from right = 1920 - x) and left-hand ones to
the left, then add safe-area insets (`DisplayServer.get_display_safe_area()` divided by the canvas scale,
minimum 72 px sides, 48 px top and bottom). Layout swap while `PlayerBase.is_hiding()`; FIRE / RELOAD only
with `PFLAG_PISTOL_DRAWN`; PISTOL only with `Inventory.has_item(pistol)`; INTERACT only with a target.

`screens.tscn` (`process_mode = ALWAYS`): title, pause, options, note, death, escape panels switched by
`Game.state_changed`; a black cover shown on `title_requested` / `run_requested` and faded out on
`run_started` / when the title is up. Menu buttons are ordinary `Button`s calling `Game.start_run()`,
`resume()`, `go_to_title()`, `close_note()`. `world_view_fx.gd` finds the node in group `world_view`, assigns
`assets/materials/post_retro.tres` if it has no material, and drives its uniforms (brightness from
`Settings`, hiding vignette from the player, death cut, fades).

---

## 6. Stalker navigation

**Decision: a navigation mesh baked at level load from the static colliders, with the stalker moved
kinematically along the path.** Reasons: the owner can move a wall or a bed in Xogot and the next run just
works (no stale baked data, no waypoints to re-link by hand on a phone); it reaches arbitrary points (noise
positions, the player, search spots) which a waypoint graph cannot; and a body that does not collide with
the world cannot get stuck on furniture.

1. `house.tscn` contains `Nav` (`NavigationRegion3D`) with an empty `NavigationMesh` sub-resource:

   | Property | Value |
   |---|---|
   | `cell_size` / `cell_height` | 0.1 / 0.1 (equal to the project's navigation defaults) |
   | `agent_radius` | 0.2 (a 0.9 m doorway keeps at least 0.4 m of mesh) |
   | `agent_height` | 1.8 (it stoops through 2.05 m doors; cellar ceiling 2.2 m) |
   | `agent_max_climb` | 0.3 |
   | `agent_max_slope` | 46 |
   | `region_min_size` | 10 (drops islands under 1 m2, e.g. table tops) |
   | `geometry_parsed_geometry_type` | `PARSED_GEOMETRY_STATIC_COLLIDERS` |
   | `geometry_collision_mask` | 1 (`world` only: doors, interact colliders and areas are never baked) |
   | `geometry_source_geometry_mode` | `SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN` |
   | `geometry_source_group_name` | `navigation_mesh_source_group` (the `Rooms` node is in this group) |

2. `HouseLevel._ready`: `nav.bake_navigation_mesh(false)` (synchronous, on the main thread, under the
   black cover), then two `await get_tree().physics_frame` (the navigation map syncs), then
   `Level.finish_setup()`. If the mesh has 0 polygons: `push_error`, and Locomotion falls back to straight
   lines so the level still runs.
3. Geometry rules that keep the bake clean: the stairs are one ramp collider (visual treads have no
   collision); hiding spots and beds are solid boxes (no interior floor); nothing walkable exists outside
   `door_front`; never scale a physics body - set mesh and shape sizes.
4. `NavAgent`: `radius 0.35`, `height 1.8`, `path_desired_distance 0.4`, `target_desired_distance 0.5`,
   `path_max_distance 1.5`, `avoidance_enabled false`, default post-processing.
5. Locomotion each physics frame while moving: `next = nav_agent.get_next_path_position()`; move
   `global_position` toward it by `speed * delta` including y (the path lies on the mesh, so stairs need no
   gravity); turn toward the travel direction at 360 deg/s (720 in `chase`). `move_and_slide` is not used.
   Arrival: `nav_agent.is_navigation_finished()`. Before accepting a target: project it to the floor
   (`y = Level.get_room(room).floor_y` when the room is known), snap with
   `NavigationServer3D.map_get_closest_point(map, p)`, and refuse it if
   `not Level.can_stalker_reach(own_room, target_room)` -> emit `unreachable` (the Brain then searches where
   it stands or picks another point). If the path ends more than 1.0 m short of the target, treat the end
   of the path as the destination.
6. Doors are not in the mesh; the path runs through doorways. While moving, if `DoorRay` hits a collider
   whose `Interactable.find_for` is a `DoorBase` with `blocks_sound()`: if `can_be_forced()` -> stop,
   `door.force_open(self)`, emit `door_shoved`, wait 1.0 s, continue; else -> stop and emit `unreachable`.
7. Path length for decisions ("at least 6 m away", "farthest from the player"):
   `NavigationServer3D.map_get_path(map, from, to, true)` summed; at most 4 such queries per second.
   `map = get_world_3d().navigation_map`.

---

## 7. How the house scene is authored

**Decision: a one-off headless builder scene that composes modular sub-scenes and box pieces from data
tables and lets Godot save `scenes/level/house.tscn`.** The result is an ordinary scene with instanced
sub-scenes and named nodes that the owner opens and edits in Xogot; after the first hand edit the file is
the source of truth and the builder is not run again (it refuses to overwrite without `-- --force`).

- `scripts/tools/house_layout.gd` (`HouseLayout`): constants only, transcribed from level_art.md (and the
  room audio table of sound.md): rooms (id, boxes, floor y, ceiling height, surface, materials, reverb bus
  / amount / uniformity, ambience layers), wall runs with openings, doors (id, scene, position, yaw,
  `room_a`, `room_b`, initial state, key), openings, rugs, stairs, props, interactables (scene, id,
  position, yaw, property overrides), bulbs, hazards (type, id, box, active, cue), emitters, points.
  State at the top how plan coordinates map to world axes.
- `scripts/tools/build_house.gd` on the root of `scenes/tools/build_house.tscn`. Run:
  `godot --headless --path P res://scenes/tools/build_house.tscn` (add `-- --force` to overwrite,
  `-- --strict` to fail on placeholders). It builds a detached tree (never added to the SceneTree, so no
  gameplay `_ready` runs), then `PackedScene.pack(root)` and `ResourceSaver.save`. Rules:
  every created node gets `owner = root`; sub-scenes are instanced with
  `scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)` and only the instance root gets an owner (so the
  file stores `instance=ExtResource(...)` plus overrides, not a copy); materials are referenced by path;
  mesh and shape resources are sub-resources of the scene. If a sub-scene or material file does not exist
  yet, place a `Marker3D` with the same name and meta `placeholder_scene`, and report it. After saving it
  reloads the file, instantiates it, re-checks node counts and ids, prints a summary, and quits with 0 / 1.

Node tree of `house.tscn`:

```
House (Node3D) house_level.gd
├─ Environment (WorldEnvironment)            values from level_art.md (section 8)
├─ Nav (NavigationRegion3D)                  section 6
├─ Rooms (Node3D)                            group navigation_mesh_source_group
│   └─ <room_id> (Node3D)  x 11
│       ├─ Shell (Node3D)        Floor (FloorSurface), Ceiling, Wall_<n>, Lintel_<n>, Rug (FloorSurface) ...
│       ├─ Props (Node3D)        instances of scenes/level/props/*.tscn
│       ├─ Interactables (Node3D) drawers, cabinet, pickups, notes, light switch + bulb, hiding spots, bank, inspect props
│       ├─ Audio (Node3D)        SfxEmitter3D nodes
│       ├─ Volume (RoomVolume)   BoxShape3D children, floor to ceiling, meeting neighbours at door centre lines
│       └─ Points (Node3D)       patrol_<room_id>_<n> (Marker3D)
├─ Doors (Node3D)                door_utility ... door_front (instances)
├─ Openings (Node3D)             RoomOpening x 4: the three of brief 3.2 + cellar_stairs-cellar
├─ Hazards (Node3D)              HazardZone: 10 creaky_board, 3 creaky_tread, 3 debris_patch, 1 dark_zone
├─ Points (Node3D)               player_spawn, title_camera (Camera3D), nest_point, retreat_point_1..3,
│                                stair_top_point, stair_foot_point, tool_wall_point
├─ Stalker (instance of scenes/stalker/stalker.tscn)
└─ Player (instance of scenes/player/player.tscn)
```

Modular pieces:

| Piece | What it is | Edited in Xogot by |
|---|---|---|
| Box piece (floor, ceiling, wall run, lintel, rug) | `StaticBody3D` (layer 1) + `Mesh` (`MeshInstance3D`, `BoxMesh`) + `Shape` (`CollisionShape3D`, `BoxShape3D`), sizes written explicitly, never scaled. A wall with a doorway = solid runs left and right + a lintel from 2.05 m to the ceiling. A wall shared by two rooms is built once | moving the body; resizing = change `Mesh.mesh.size` and `Shape.shape.size` (textures re-tile by themselves, section 8) |
| Stairs | one `FloorSurface` (`stairs`) with a rotated box as ramp + 12 visual tread boxes without collision + `creaky_tread` zones on treads 3, 6, 10 | - |
| Prop | `scenes/level/props/<prop_id>.tscn`: `StaticBody3D` root (layer 1) with a few box / cylinder / prism meshes and one or two box shapes; at most 12 mesh nodes per prop | moving / rotating the instance |
| Interactables, doors, hiding spots, bulbs | scenes of package `interactables` (5.6), properties overridden per instance (`instance_id`, `room_id`, `room_a`, `room_b`, `initial_state`, `required_key`, `item_id`, `container_id`, `thought_id`, `bulb_path`) | moving the instance, changing exports |
| `RoomVolume`, `RoomOpening`, `HazardZone`, `SfxEmitter3D`, `Marker3D` points | plain nodes with foundation / audio scripts | moving, resizing their boxes, changing exports |
| Stalker, Player | one instance each | - |

`HouseLevel` (`house_level.gd`): registers the `Points` children with `Level.register_point`; bakes the
navmesh (section 6); `Level.set_tracked(title_camera)` and makes it current when `Game.state == title`,
otherwise tracks the player and makes the player camera current; calls `Level.finish_setup()`.
Direct-run mode: if the house is the tree's current scene (owner pressed "play scene" in Xogot) it adds
`Main.HUD_SCENE` on a `CanvasLayer` if the file exists and calls `Game.start_run()` + `Game.begin_play()`.

---

## 8. Retro rendering (how; the look and its values are level_art.md's)

| Feature | Implementation |
|---|---|
| Low internal resolution, chunky pixels | The 3D world renders in `WorldViewport`, a `SubViewport` inside `WorldView` (`SubViewportContainer`, `stretch = true`, `stretch_shrink = 4`, nearest filter): 480 x 270 on 16:9, about 585 x 270 on a 19.5:9 phone. The UI stays at full resolution. Viewport 3D scaling is not used (it is bilinear) |
| Dither + colour depth + brightness + vignette + fade | One `canvas_item` shader (`post_retro.gdshader`) as the material of `WorldView`. It samples the viewport texture, takes the low-res pixel coordinate from `UV / TEXTURE_PIXEL_SIZE`, adds a 4 x 4 ordered (Bayer) threshold, quantises each channel to `color_levels` steps, then applies `brightness`, `vignette` (0-1, hiding), `fade` (0-1 to black). One full-screen pass over a tiny texture |
| Vertex snapping (wobble) | In `psx_lit.gdshader` `vertex()`: compute the clip-space position, divide by w, round x/y to the grid `global uniform vec2 psx_snap_resolution`, multiply back, write `POSITION` |
| Affine texture warp | Same shader: pass `UV * w` and `w` as varyings and divide in `fragment()`; blended with the correct UV by `global uniform float psx_affine_amount` (0 = off) |
| Textures | 64 or 128 px PNGs generated by `scenes/tools/build_textures.tscn` (`Image` API, deterministic seed), sampled with `filter_nearest, repeat_enable`, no mipmaps; imported lossless, not VRAM-compressed |
| No UV authoring | `psx_lit` has `world_uv` mode: UV = world position projected on the dominant normal axis x `tiles_per_metre`. Any box of any size tiles correctly, also after the owner resizes it |
| Lighting | Per-pixel Lambert (`diffuse_lambert, specular_disabled`), so the flashlight cone shows on large unsubdivided boxes. If level_art.md asks for per-vertex lighting on some props, add `render_mode vertex_lighting` in a second shader file and subdivide those meshes (<= 0.5 m); do not use the project-wide force setting |
| Darkness | `WorldEnvironment`: `background_mode = BG_COLOR` black, `ambient_light_source = AMBIENT_SOURCE_COLOR` with a small energy (the brief's "darkness floor"), `reflected_light_source = REFLECTION_SOURCE_DISABLED`, tonemap linear; glow, SSAO, SSR, SDFGI, volumetric fog all off |
| Fog | `fog_enabled = true`, `fog_mode = FOG_MODE_DEPTH`, `fog_depth_begin` / `fog_depth_end` / `fog_light_color` from level_art.md. Custom shaders receive it automatically |
| Lights | `OmniLight3D` for bulbs, furnace, muzzle flash (no shadows); one `SpotLight3D` flashlight with `shadow_enabled` |
| Self-lit surfaces | `psx_unlit.gdshader` (`unshaded`) for bulb glass, furnace mouth, muzzle sprite |
| Culling | `visibility_range_end` = fog end + 2 m on props; camera `far` = fog end + 2 m |

Materials are `ShaderMaterial` resources in `assets/materials/` (one per material id in level_art.md)
using `psx_lit` with a texture, tint and `tiles_per_metre`. Shader checks: headless cannot compile
shaders. If available, run `xvfb-run -a godot --rendering-driver opengl3 --path P res://scenes/test/test_visuals_ui.tscn`
(software GL) and require no shader errors; the owner's first Xogot run is the real check, so keep the three
shaders short and conservative.

---

## 9. Performance budget (iPhone 12 or newer: 60 fps; never below 30)

| Item | Budget |
|---|---|
| 3D resolution | 270 px high (`stretch_shrink` 4); exported, 3 or 5 are the fallbacks |
| Draw calls in view | <= 250 |
| Triangles | <= 40 000 in the level, <= 20 000 in view; stalker <= 800; pistol <= 150 |
| Mesh nodes in the house | <= 450 `MeshInstance3D` |
| Lights | <= 6 enabled at once; exactly 1 shadow caster (flashlight), atlas 1024, hard filter; no `DirectionalLight3D` |
| Textures | <= 128 x 128, <= 40 files, < 8 MB in memory, no mipmaps |
| Shaders | 3 custom shaders, no screen-texture reads in the world, no transparency in the world except the muzzle sprite |
| Physics | 60 Hz; 2 kinematic bodies; <= 60 areas; <= 12 raycasts per frame on average (sight 10 Hz, targeting 15 Hz, probes per step) |
| Navigation | bake <= 500 ms at load; <= 4 path queries per second |
| Audio | <= 26 one-shot voices (16 + 6 + 4) + <= 22 loops (10 + 12); <= 3 reverb buses; 44.1 kHz; one-shots mono WAV, loops OGG; audio memory <= 60 MB |
| Script time | < 2 ms per frame; no allocations in per-frame loops (reuse query objects and arrays) |
| Memory / loading | < 300 MB total; boot to title < 5 s; run (re)start < 1.5 s |

---

## 10. Work packages

`foundation` is built first and merged; the other seven are then built at the same time. A package edits
only its own files (section 2). Its tests use foundation base classes as stand-ins for other packages.
Every package must also pass: the `--import` run, `gdformat --check`, `gdlint`, and its test scene with exit
code 0 and no `SCRIPT ERROR` / `ERROR:` lines. Test scenes double as sandboxes when not headless (3.11).

### 10.1 `foundation`

- **Owns**: everything tagged F in section 2.
- **Provides**: the project, settings and layers of section 1; `default_bus_layout.tres` built from
  sound.md; all seven autoloads fully working; every class of 3.1 and 3.9 with working defaults; `Main`;
  `TestCase`; `assets/audio/sfx_manifest.json` copied from the spec folder (or `{"version":1,"clips":[]}`
  if absent); the folder skeleton.
- **Depends on**: brief.md (ids, texts, shared numbers), sound.md (bus table).
- **Acceptance** (`test_foundation.tscn`):
  1. `--import` exits 0; `godot --headless --path P --quit-after 120` boots `main.tscn` without errors.
  2. Every autoload exists and has every function and signal listed in section 3 (`has_method`, `has_signal`).
  3. `Ids` arrays have the sizes of brief 4 (11 rooms, 6 surfaces, 11 interactable types, 9 stalker states,
     6 game states, 5 death causes, 8 doors, 10 storages, 7 lights, 7 hiding spots).
  4. Game flow: title -> `start_run` + `begin_play` -> `playing`; `open_note(note_02)` -> `reading`, tree
     paused, `close_note` -> `playing` and objective `obj_chain`; `pause` / `resume`; `kill_player(heard)` ->
     `dead` + `player_died`; `start_run` again resets flags, inventory, clock; `escape` -> `escaped`.
  5. Menace: adding `crowbar` raises it to 2 and shows `obj_need_key`; `boards_left = 2` raises it to 3; it
     never drops.
  6. Inventory: fourth battery refused (`add_item` returns 0 at 3 spares); `reset` leaves only `flashlight`.
  7. Noise formula, two `RoomVolume`s in the scene: loudness 0.30 same room -> radius 9.0; perceived 0.5 at
     4.5 m; other room -> 7.2; other floor -> 4.5; `mask 0.5` halves it; loudness 0.85 -> perceived 1.0 at 50 m;
     loudness 0 emits nothing.
  8. Sfx with no backend: registered test group of 3 clips -> 30 picks never repeat back to back;
     `play_noise` emits `sound_played` and a noise event with the clip's loudness; explicit loudness wins;
     unknown group returns -1.
  9. Level: `room_at`, `floor_at`, adjacency, `can_stalker_reach` false through a `locked` `DoorBase` and
     true once `closed`; `get_acoustic` returns all four classes in a 3-room fixture.
  10. `SurfaceProbe` returns `tile` on a tile `FloorSurface`, `debris` inside an active `debris_patch`,
      hazard `creaky_board` inside one; `Interactable.find_for` resolves a nested collider.
  11. `Controls`: dead zone (0.1 -> ZERO, 0.5 -> unit vector), press / release signals with held time,
      disabled state blocks everything but `pause`.
  12. Every bus named by a manifest clip exists in `AudioServer`.

### 10.2 `audio_runtime`

- **Owns**: files tagged A.
- **Provides**: `scenes/audio/audio_runtime.tscn` (root extends `SfxBackend`) implementing 4.3-4.10;
  `SfxEmitter3D`; the audit tool.
- **Depends on**: foundation; sound.md and the manifest (names, values).
- **Acceptance** (`test_audio_runtime.tscn`; clips are registered with `Sfx.register_clip` using tiny
  generated `AudioStreamWAV`s, so no audio files are needed):
  1. `Sfx.has_backend()`; a 3D one-shot returns a handle > 0 and `is_playing` is true on the next frame.
  2. 60 one-shots in one frame never use more than the 16 + 6 pooled players; no node is created.
  3. Every 3D pool player has `area_mask == 32`; `max_distance` follows the clip.
  4. `play_loop` + `set_volume` + `stop(handle, 0.2)`: playing, then silent and released within 0.4 s.
  5. `play_on(target)` follows the target; freeing the target stops the voice.
  6. Occlusion fixture (3 `RoomVolume`s, one `DoorBase`, tracked listener): source behind the closed door
     -> voice bus is the wall bus; after `set_state(open)` it is `clip.bus` within 0.3 s; source on the
     other floor -> floor bus; in twin mode (`wall_bus` / `floor_bus` empty) `B.wall` and `B.floor` exist
     for every 3D bus `B` in use and send to `B`.
  7. Ambience: moving the tracked node between two rooms leaves exactly the new room's layer groups
     playing after `ambience_fade_s`; cue `s2_started` lowers `ambience_bus` volume, `s2_emerged` restores it.
  8. Tension: a registered `StalkerBase` going `patrol` -> `search` -> `chase` -> `patrol` gives levels 0, 1, 2, 0.
  9. Hiding muffle: a `PlayerBase` emitting `hiding_entered` moves the world low-pass to
     `hidden_cutoff_hz` within `muffle_fade_s`; `hiding_exited` returns it to 20 000 Hz or more.
  10. Paused tree: world voices report `stream_paused`; a clip on an unpaused bus still plays.
  11. Heartbeat interval is 0.86 s at 12 m and 0.43 s at 1 m (+/- 0.05).
  12. `audit_sfx.tscn` runs and exits 0 in non-strict mode.

### 10.3 `player`

- **Owns**: files tagged P.
- **Provides**: `scenes/player/player.tscn` (root extends `PlayerBase`) per 5.1-5.4, with an empty
  `WeaponMount`.
- **Depends on**: foundation; brief 5 and 7; sound.md (group names).
- **Acceptance** (`test_player.tscn`: a 12 x 12 m wood `FloorSurface`, a tile strip, one `creaky_board`
  zone, a wall; driven through `Controls`):
  1. Walk 2.0 s forward: distance 4.4 m +/- 0.3; footstep noises tagged with the wood group, loudness 0.16
     +/- 0.005, count 4 +/- 1.
  2. Crouch: eye height 0.95 after 0.3 s, speed 1.1, step loudness 0.048; cannot stand under a 1.3 m ceiling.
  3. Sprint: speed 4.6, step loudness 0.384, stamina empty after 5.0 s +/- 0.2, then no sprint for 4 s and
     exactly 4 noises of 0.20.
  4. Tile strip gives the tile group and 0.18; the creaky zone adds one 0.30 noise per pass (0.08 crouched).
  5. Look: 100 px of drag at sensitivity 1.0 turns 18 degrees; pitch clamps at +/-75.
  6. Flashlight: toggle emits 0.04 and flips `PFLAG_FLASHLIGHT_ON`; with charge forced to 5 s it dies after
     5 s; hold 0.5 s with a spare -> 2.0 s later charge ratio 1.0 and one battery fewer;
     `set_in_dark_zone(true)` turns it off within 0.7 s and `false` relights it.
  7. Interaction with three test `Interactable`s 1.5 m ahead: TAP fires on press; QUICK_SLOW gives `quick`
     on a 0.1 s tap and `slow` at 0.3 s of hold; HOLD of 0.8 s finishes after 0.8 s, sets `PFLAG_BUSY`, blocks
     movement, and releasing at 0.4 s cancels. A target behind the wall or 2.5 m away is never acquired.
  8. Hiding with a `HidingSpotBase` of each kind: state `hiding` after the kind's enter time; body
     collision off; look clamped to the kind's yaw; `exit_hide` restores state and collision.
  9. Breath: holding 7.0 s -> `gasped` + noise 0.35, then 2.0 s lockout; refill to full in 4.0 s.
  10. `Game.kill_player` -> movement state `dead`, no response to `Controls`.

### 10.4 `interactables`

- **Owns**: files tagged I.
- **Provides**: the scenes of 5.6 with the stated origins, children and exports.
- **Depends on**: foundation; brief 2, 5.2, 6.3, 7; sound.md.
- **Acceptance** (`test_interactables.tscn`, actor = a plain `PlayerBase`; timings +/- 0.1 s; noise checked
  through `NoiseBus.noise_emitted`):
  1. Door: quick open 0.35 s / 0.45; slow open 1.8 s / 0.10; quick close 0.55; slow close 0.10; leaf layer is
     2 when closed and 16 when open; `force_open` opens with no noise event.
  2. Locked door: 0.30 + `think_study_locked`; with `key_study` in `Inventory`: 1.0 s, 0.15, state `closed`,
     flag `study_unlocked`.
  3. Cellar door: 0.30 + `think_cellar_padlock`; cue `s2_burst` -> `broken`, `is_passable()`.
  4. Drawer and cabinet: quick 0.25 s / 0.30, slow 1.2 s / 0.06; a contained pickup is unavailable while
     closed and can be taken once open.
  5. Pickups: battery / ammo / pistol 0.03, key 0.06, crowbar 0.25; `Inventory` counts change; the fourth
     battery stays in the world.
  6. Note: state `reading` and `note_opened` with the brief's text; after `close_note` the note is gone.
  7. Light: switch -> `on`, `Level.is_room_lit` true, noise 0.05; `start_dying(1.5)` -> `burst` after 1.5 s;
     a burst light cannot be switched on; `Level.light_state_changed` fired each time.
  8. Hiding spots: `interact` calls `enter_hiding`; `begin_enter` noise 0.15 / 0.30 / 0.05 by kind; anchors
     exist and the view anchor height matches the kind; occupied spot is not interactable; `tear_open` emits.
  9. Piggy bank: hold 0.8 s -> noise 1.0, flag `bank_smashed`, `key_study` pickup available.
  10. Front door: without crowbar -> `think_boards`; with it: each hold start 0.50, each board 3.0 s and 0.90,
      progress kept across a release, `boards_left` 3 -> 0, menace 3 after the first; deadbolt needs the key,
      1.5 s, 0.20; drag 2.0 s, 0.50, state `open`; a `PlayerBase` body entering the exit trigger -> `escaped`.
  11. Inspect props: `think_window` + 0.20 rattle; `think_back_door`.
  12. Every scene's interact collider is on layer 16 (or the documented layer) and nothing is on layer 1
      except hiding-spot shells.

### 10.5 `stalker`

- **Owns**: files tagged S.
- **Provides**: `scenes/stalker/stalker.tscn` (root extends `StalkerBase`) per 5.7 and section 6.
- **Depends on**: foundation; brief 2.6 and 6; sound.md.
- **Acceptance** (`test_stalker.tscn`: a built-in mini level - three rooms and a corridor of `FloorSurface`
  boxes and walls, `RoomVolume`s, a `NavigationRegion3D` baked at start with the section 6 settings, two
  `DoorBase` doors (one closed, one locked), a `LightBase`, a `HidingSpotBase`, patrol / retreat / nest
  points, a `PlayerBase`; durations may be shortened through exports, defaults are asserted separately):
  1. Exported defaults equal brief 6.4-6.7 (spot-check 20 values including all four menace columns).
  2. Navmesh has polygons; it walks from one room to another and arrives within 0.6 m.
  3. Closed door on the path: `force_open` called, at least 1.0 s lost, then it passes; target behind the
     locked door: never passes, `unreachable` handled without errors.
  4. Dormant: a 0.35 noise fires `s1_stir`; a second one inside 10 s does not; a 0.2 noise does not.
  5. Breakout: after `set_flag(bank_smashed)` cues arrive at 0, 2.5, 4.0, 5.5, 6.5, 7.0 s (+/- 0.15), then
     state `investigate`, menace 1, flag `stalker_released`.
  6. Hearing: faint noise -> sub-step `listen` ~2 s then patrol resumes; two faint noises within 6 s ->
     `investigate`; one clear noise -> `investigate` at once; in `stagger` nothing is heard.
  7. Sight: standing player 2.5 m in front in the dark -> `chase` after ~0.5 s with cause `saw_close`;
     crouched at 2.5 m -> not noticed in 3 s; flashlight flag on at 12 m -> noticed (~1.0 s, `saw_light`);
     behind a wall or behind its back -> never; beam rule fires from behind at 8 m.
  8. Chase -> within 1.2 m -> `attack` -> after 0.6 s `Game.state == dead` with the recorded cause; losing
     sight for 3 s ends in `search`.
  9. `apply_hit` during `attack` cancels the kill: `stagger` 2.5 s, `retreat` to the farthest retreat
     point, stays the first-hit time, back to `patrol`; `apply_hit` in `retreat` returns false.
  10. Bulb within 4 m gets `start_dying`; switching a light on during `patrol` sends it to that room, the
      bulb ends `burst`, then an 8 s search without inspections.
  11. Search with the player hidden in the room's spot the first time: it inspects that spot; not holding
      breath for 1.0 s -> dead `heard_breath`; holding for the inspect time -> it leaves, cue
      `first_search_ended`.
  12. Nest return: `Inventory.add_item(crowbar)` -> cues `s6_started`, `s6_stair_pause`, `s6_ended` in order
      and flag `nest_return_done`.

### 10.6 `gun`

- **Owns**: files tagged G.
- **Provides**: `scenes/gun/pistol.tscn` per 5.5; works as a child of any node under a `PlayerBase` camera.
- **Depends on**: foundation; brief 5.4, 6.6; sound.md.
- **Acceptance** (`test_gun.tscn`: a `PlayerBase` with a `Camera3D`, the pistol under it, a `StalkerBase`
  10 m ahead, a movable wall):
  1. Before the pickup the `pistol` action does nothing; after `Inventory.add_item(pistol)` magazine is 2.
  2. Draw takes 0.4 s (noise 0.05) and sets `PFLAG_PISTOL_DRAWN`; holster 0.3 s clears it.
  3. Shot: noise 1.0, magazine 1, `ammo_changed`, `add_recoil(3, 0.3)` called, flash light on then off
     within 0.15 s, casing noise 0.06 about 0.5 s later.
  4. Aim assist: stalker 3 degrees off centre -> `was_hit` fires; 6 degrees off -> no hit; wall in between
     -> no hit; 19 m away -> no hit.
  5. Two presses 0.2 s apart fire once (0.6 s minimum).
  6. Empty magazine: dry click 0.10, no hit.
  7. Reload with 2 reserve: 2.2 s, noise 0.25, magazine +2, reserve 0; no reload with 0 reserve.
  8. No fire while movement state is `sprint` or `hiding`, while `PFLAG_RELOADING`, or while
     `Game.state == reading`; entering hiding holsters it.

### 10.7 `level`

- **Owns**: files tagged L.
- **Provides**: `scenes/level/house.tscn` (built by the builder), the props, `HouseLevel`, the layout data.
- **Depends on**: foundation; level_art.md (everything spatial); brief 2.3, 3; sound.md (room reverb and
  ambience values, emitter list). Uses scenes of other packages only by path through the builder, with
  placeholders while they are missing.
- **Acceptance** (builder run + `test_level.tscn`, which instances `house.tscn` and awaits `Level.level_ready`):
  1. The builder exits 0, the saved file contains `instance=ExtResource` entries, and re-running without
     `--force` leaves the file untouched.
  2. All 11 rooms have a `RoomVolume`; summed area < 250 m2; each volume's reverb properties and
     `ambience_layers` equal sound.md's room table.
  3. Every instance id of brief 4 exists (node or reported placeholder): 8 doors, 10 storages, 7 lights
     with bulbs, 7 hiding spots, 10 pickups, 5 notes, `piggy_bank`, both inspect props.
  4. Points: `player_spawn` in `utility_room`, `nest_point` in `cellar`, 3 retreat points, >= 10 patrol
     points with >= 1 per ground-floor room and 3 in `hallway`.
  5. Hazards: 10 `creaky_board` (4 / 2 / 2 / 1 / 1 by room), `creaky_tread` on treads 3, 6, 10, 3
     `debris_patch` (the kitchen one inactive with `activate_on_cue = s2_burst`), 1 `dark_zone`.
  6. Door start states and light start states match brief 3.2 and 6.4.
  7. Room graph: the loop kitchen - hallway - foyer - living_room - kitchen is closed; the six dead ends
     have one connection each.
  8. Navmesh bakes in < 2 s with polygons on both floors; paths exist from `nest_point` to every patrol
     point and from `player_spawn` to the `door_front` doorway; every doorway is crossed by a path.
  9. Path lengths: `door_cellar` -> `door_child_bedroom` >= 13 m; `stair_foot_point` -> `tool_wall_point`
     >= 9 m; `hide_foyer_closet` is 2-3 m from `door_front`.
  10. Every floor under a patrol point probes to that room's main surface; all six surface ids occur.
  11. Budgets: <= 450 `MeshInstance3D`, estimated triangles <= 40 000, <= 12 lights, and no light under
      `Rooms`, `Doors` or `Hazards` has shadows enabled (the player's flashlight is the only shadow caster).
  12. Only bodies under `Rooms` are on layer 1; nothing walkable lies outside `door_front`.

### 10.8 `visuals_ui`

- **Owns**: files tagged V.
- **Provides**: the three shaders, the material library, generated textures and icons, theme, `hud.tscn`,
  `touch_controls.tscn`, `screens.tscn`.
- **Depends on**: foundation; level_art.md (look values, material and texture list, UI visuals); brief 9.
- **Acceptance** (`test_visuals_ui.tscn`; touch is simulated with `Input.parse_input_event`):
  1. `build_textures.tscn` exits 0; every texture is <= 128 px; every material id of level_art.md loads as a
     `ShaderMaterial` whose shader is `psx_lit` or `psx_unlit`.
  2. HUD and screens instantiate without errors with no player registered, and again with a `PlayerBase`.
  3. Touch at (300, 800) then drag 100 px up -> `Controls.move` is (0, 1); drag 10 px -> ZERO (dead zone).
  4. Touch at (1200, 400) dragged 50 px right -> `consume_look().x` is 50.
  5. With a target set on the player, a touch at the INTERACT centre emits `action_pressed(interact)`, and
     the release emits `action_released` with the held time; two fingers (stick + button) work together.
  6. A touch that starts on CROUCH and drags 40 px also produces look delta.
  7. Visibility: FIRE and RELOAD only with `PFLAG_PISTOL_DRAWN`; PISTOL only after the pickup; INTERACT
     only with a target; hiding layout (PEEK, HOLD BREATH, EXIT) replaces the play layout while hiding.
  8. Noise ring: a `NoiseBus` event spawns a pulse; none when `Settings.noise_ring` is false.
  9. Text lines: objective shows 5 s, thought 3.5 s, a tutorial id shows once.
  10. Screens follow `Game.state`: title, pause (with the objective line), note text, death line per cause
      (all five), escape lines; their buttons call the `Game` functions.
  11. Options change `Settings` and survive `load_settings()`.
  12. The node in group `world_view` receives the post material; optional software-GL run shows no shader
      errors.

---

## 11. Integration order

Done by one integrator after all eight packages pass their own checks. The integrator may edit the two
seam files named below; nothing else changes owner.

1. Merge `foundation`, then the seven packages (no file overlaps by construction).
2. Put the final `sfx_manifest.json` and the generated audio under `assets/audio/`; run `--import`; commit
   the `.import` and `.uid` files.
3. Rebuild `default_bus_layout.tres` if sound.md changed; run `test_foundation` (check 12 now covers the
   real manifest).
4. Seam 1 - `scenes/player/player.tscn`: instance `scenes/gun/pistol.tscn` as a child of
   `Head/Camera/WeaponMount`.
5. Run the house builder with `-- --force --strict` now that every sub-scene and material exists: zero
   placeholders. Commit `house.tscn`. From here on the file is hand-edited, not rebuilt.
6. Seam 2 - `scenes/main.tscn`: instance `hud.tscn` under `HudLayer` and `screens.tscn` under `ScreenLayer`,
   assign `post_retro.tres` to `WorldView`.
7. Run all eight package tests again on the merged tree, then `test_level` in strict mode.
8. Run `test_integration.tscn` (boots `main.tscn` logic headless): title -> `start_run` -> level ready,
   player and stalker registered, navmesh present; smash the bank through its interactable -> breakout cues
   -> stalker loose; force `chase` next to the player -> `dead` with a cause -> `start_run` -> `playing`
   with everything reset; give both items, finish the three boards, deadbolt and drag through the
   interactable API, warp the player into the exit trigger -> `escaped`; `go_to_title` -> `title`. Twice in
   a row without relaunching.
9. Run `audit_sfx.tscn -- --strict`: every hook resolves to a manifest group with a file on disk; compare
   each row of brief 6.3 with the manifest loudness of the group its hook plays.
10. `gdformat --check`, `gdlint`, and a 600-frame headless run of the main scene with no errors.
11. Owner pass in Xogot: open the project (no errors), play from the title, check the look (shaders compile
    only on a real renderer), touch layout on the phone, and sound with headphones.

Open points for the Game Director (implemented as stated until told otherwise): house-wide noises are
heard at perceived 1.0; death-cause precedence in 5.7; starting to sprint cancels a reload; the prompt for
a fourth battery; the texts marked `# COPY: Game Director`.
