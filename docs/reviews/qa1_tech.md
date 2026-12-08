# QA 1 - Technical Director's review of the joined game

Reviewed against `docs/specs/tech.md`. Evidence: every game script, scene and shader named in a finding
was read; `project.godot` was compared with section 1 line by line; section 3 was compared with the code
by script (377 names, 265 signatures); `house.tscn` and its sub-scenes were walked and counted by script;
the latest full test run (16 of 16 steps pass), the 600-frame run of the main scene (no warning, no
error), `gdlint` and `gdformat --check` (both clean, run here) and the renderer's frames `36_options` and
`37_play_hud` were read. Nothing in the game was changed. No renderer and no phone exist on this machine:
frame rate, shader translation on Metal, touch feel and iOS behaviour are inferred and are marked so.

## Verdict

**The build is sound and close to my spec. It is not yet ready for the owner's first phone play-test,
for four reasons, all small to fix.**

1. **The look-sensitivity adjuster exists but a thumb cannot work it.** It is the first row of Options
   (title and pause), range 0.5x-2.0x, applied at once and saved. Its touch target is 28 px high on a
   1080 px canvas - under 2 mm on a phone - and it shows no number. The same holds for the other two
   sliders and both toggles. TEC-01.
2. **The game keeps running blind when the app loses focus.** Nothing pauses it. TEC-02.
3. **Late content cannot be reached on a phone.** The debug starts work only when `house.tscn` is run by
   itself, and that run has no pause, note, death or options screens: the first note freezes it for good.
   The `finale` start also kills a standing player in under three seconds. TEC-03, TEC-06.
4. **Frame rate is unknown and cannot be read.** By count the worst view draws 450-600 meshes against my
   budget of 250, and neither the frame rate nor the draw count can be seen on the phone. TEC-04, TEC-05.

Requirements checked against evidence: **46. Met: 41.** Four of the five misses are my own spec being
stale (file tree, test harness, fallback table, the `format=3` rule) and are corrected in the spec's new
appendix. The fifth is the draw-call budget.

### The six checks in short

| Check | Result |
|---|---|
| 1. First open in Xogot | `project.godot` matches section 1 in every line. 188 of 189 scene and resource files are `format=3`; `scenes/level/house.tscn` is `format=4` because Godot 4.4 wrote it and it stores 168 mesh arrays as bytes. Godot 4.3 and later read format 4 and the project already needs 4.4, so a Xogot that opens the project loads the house (not verified on a device). Every game script has its `.uid` and every one of the 78 PNG and 150 sound files has its `.import` in the repo; `.godot/` is not tracked; every generated file (house, textures, bus layout, sounds, manifest) is committed, so nothing needs a desktop or a build step. Shaders: 6 surface shaders and 1 post shader, no screen or depth reads; they use instance uniforms, global uniforms and `discard`, all supported by the `mobile` renderer. iOS-different calls: the sound manifest is read with `FileAccess` (a plain file inside Xogot; an export needs `*.json` in its filter, the README says so), settings go to `user://settings.cfg`, no threads, no `quit()` outside tests. Safe-area insets, per-finger touch roles and cancelled touches are handled in `touch_controls.gd`; both pointer emulations are on. Missing: any reaction to the app losing focus (TEC-02) |
| 2. Performance by counting | See TEC-04. The largest risks, in order: draw calls (450-600 in the worst view, no occlusion culling, far plane 30 m in a house 22 m long); no hidden-surface removal on Apple GPUs because every surface shader holds a `discard` (small at 640 x 360); the house scene parsed again on every TRY AGAIN (TEC-08); everything else is far inside budget: 8816 triangles of 25 000, 15 lights with one shadow caster, 19 small particle nodes, 177 static bodies, about 14 ray or point queries a frame, navmesh bake 20 ms here, 12.7 MiB of sound on disk with all streams preloaded at boot, 51 per-frame callbacks none heavier than a 163-item loop at 15 Hz |
| 3. Contracts | All 377 names of section 3 exist. 264 of 265 signatures match; `TestCase.run()` returns `bool` (ruled as built). No game file refers to a test file. Test hooks in game code are two public calls (`Sfx.set_backend()`, `LookSettings.load_or_default()`), harmless. Ordering trap: the stalker emits `state_changed` before the new state's `enter()`; no game code is caught by it, it is now written into the spec. The 150 ms blocking audio wait runs only when the app is torn down. A normal boot prints nothing |
| 4. Tests | 16 steps, about 70 s of test time plus the import, pass from a fresh clone. They protect the contracts, each package's rules and the whole loop through the real controls. Holes: nothing is ever drawn (shaders, lights, post, real safe areas); no test works a menu control through an input event (they set `.value` or emit `pressed`), so a control nobody can touch passes - TEC-01 adds the first such test; app focus loss (TEC-02); the stalker half of the playthrough is still being written by another coder. Two test files sit at gdlint's 1000-line limit (TEC-07) |
| 5. Repo for the owner | 992 tracked files, 20 MB of working tree. Nothing committed that Godot generates. CI runs `gdlint` and `gdformat --check` only, both clean. Wrongly committed: four sound ledgers with dead download links and scratch paths (TEC-10). The README does not tell the owner how to play (TEC-09) |
| 6. Stale spec | Corrected in `docs/specs/tech.md`, appendix "First review of the joined game - rulings" |

## Findings

| Id | Severity | Package | Title | Fix now |
|---|---|---|---|---|
| TEC-01 | major | ui | The look-sensitivity slider and the other options cannot be worked by thumb, and show no value | yes |
| TEC-02 | major | foundation | The game does not pause when the app loses focus or goes to the background | yes |
| TEC-03 | major | foundation | Debug starts need a direct run of `house.tscn`, which has no screens | yes |
| TEC-04 | major | foundation | Draw calls about twice the budget by count; no frame-rate or draw-call readout on the phone | yes |
| TEC-05 | minor | player | The torch's shadow cannot be switched off from the inspector | yes |
| TEC-06 | minor | level | The `finale` debug start kills a standing player in under 3 s | yes |
| TEC-07 | minor | tests_tools | Test files at gdlint's 1000-line limit: the fix pass cannot add a check | yes |
| TEC-08 | minor | foundation | The house scene is read and parsed again on every TRY AGAIN | no |
| TEC-09 | minor | docs | The README does not tell the owner how to play, set options, choose a debug start or tune | yes |
| TEC-10 | polish | sound_assets | Sound ledgers in the repo hold dead signed links and session scratch paths | no |
| TEC-11 | polish | tests_tools | `run_tests.sh` names this build session's lock path and needs Linux tools | no |

## Findings in full

### TEC-01 - The look-sensitivity slider and the other options cannot be worked by thumb, and show no value (major, ui, fix now)

**Where.** `scenes/ui/screens.tscn`: `Options/Panel/Rows/Sensitivity/Slider`, `.../Brightness/Slider`,
`.../Volume/Slider` (each `custom_minimum_size = Vector2(380, 28)`, `size_flags_vertical = 4`);
`Options/Panel/Rows/NoiseRing/Toggle`, `.../Vibration/Toggle` (each `custom_minimum_size = Vector2(28, 28)`,
`size_flags_vertical = 4`). `scripts/ui/options_panel.gd`. `scripts/test/test_ui_screens.gd` check 14.

**Evidence.** The adjuster is built and wired: the slider (0.5-2.0, step 0.05, value 1.0) calls
`Settings.set_value(&"look_sensitivity", v)`, which clamps, saves `user://settings.cfg` and emits
`changed`; `player.gd` multiplies every look delta by `look_deg_per_px * Settings.look_sensitivity` each
physics frame; Options opens from the title's OPTIONS and the pause screen's OPTIONS. But each slider's
rectangle is 380 x 28 canvas px inside a 90 px row, and each toggle is 28 x 28. The canvas is 1080 px high;
on a 6.1 inch iPhone that is 0.06 mm a pixel, so the target is 1.7 mm high. Apple's minimum of 44 points
is 122 px on that canvas. Frame `36_options.png` shows a thin line with a 28 px handle and no number.
level_art B6.4 fixes only what is drawn (2 px line, 28 px handle, 28 px box), not the touch target. Test 14
sets `sens.value = 1.5` in code; no test touches the control.

**Ruling.**
1. The adjuster stays where it is: first row of Options, label "Look sensitivity", 0.5 to 2.0 in steps of
   0.05, default 1.0, applied at once, saved in `user://settings.cfg`, opened from both the title and the
   pause screen. No second control and no new screen.
2. Each of the three sliders takes touches in a rectangle at least 380 px wide and 84 px high. A press
   anywhere in it moves the handle under the finger; a drag follows the finger. What is drawn does not
   change: a 2 px line and a 28 px square handle, centred in that rectangle.
3. Each of the two toggles takes touches in a rectangle at least 84 x 84 px. The drawn box stays 28 px
   and keeps its place at the right end of the row.
4. Each slider row shows its value as text between the label and the slider, right-aligned, in the row
   label's font, in a `Label` named `Value` at least 110 px wide (`Options/Panel/Rows/Sensitivity/Value`,
   `.../Brightness/Value`, `.../Volume/Value`). Sensitivity and brightness read as `1.00x` (two decimals
   and an `x`), volume as a whole percent (`80 %`). The text follows the handle while it is dragged.
5. The panel stays 900 x 620 and the rows stay 90 px. `Settings.set_value` may go on saving at every step.

**Acceptance.** In `test_ui_screens.gd` check 14, Options open from pause on the 1920 x 1080 canvas:
(a) the sensitivity slider's `get_global_rect().size.y` is at least 84 (today 28). (b) With sensitivity at
1.0, a left mouse press and release pushed through the root viewport at 75 % of the slider's width and
30 px above its vertical centre leaves `Settings.look_sensitivity` between 1.55 and 1.70 (today it stays
1.0: the point misses the rectangle). (c) Both toggles' rectangles are at least 84 x 84 (today 28 x 28) and
a press and release 25 px left of the noise-ring toggle's centre flips `Settings.noise_ring` (today it
misses). (d) After `sens.value = 1.5` the node `Panel/Rows/Sensitivity/Value` reads `1.50x` (today there
is no such node). (e) The earlier checks of 14 still pass.

### TEC-02 - The game does not pause when the app loses focus or goes to the background (major, foundation, fix now)

**Where.** `autoload/game.gd` (no `_notification`); `docs/specs/tech.md` 3.4 (my spec never asked).

**Evidence.** A search of every game script finds `_notification` only in `audio_runtime.gd`, for
`NOTIFICATION_PREDELETE`. `Game.pause()` is reached only from the `pause` action. From the engine's iOS
code (read from memory, not seen on a device): when the app stops being active the engine stops drawing
and sound and sends `NOTIFICATION_APPLICATION_FOCUS_OUT`; in the background it sends
`NOTIFICATION_APPLICATION_PAUSED`; on return it carries on from the same frame. So a call banner, the
control centre, the app switcher or a look at the Xogot editor returns the owner into a live game with no
thumb down. A player who stands still in the stalker's sight is dead in 2.8 s (TEC-06's log).

**Ruling.** `Game` reacts to `NOTIFICATION_APPLICATION_FOCUS_OUT` and to
`NOTIFICATION_APPLICATION_PAUSED`: if `state` is `playing` it calls `pause()`, exactly as the PAUSE button
does, so the owner returns to the pause screen and held actions end the way they do for any pause. In
`title`, `reading`, `paused`, `dead` and `escaped` nothing happens. Nothing happens on focus-in or resume:
the game never resumes by itself. No new signal and no new public function.

**Acceptance.** In the foundation tests: after `Game.start_run()` and `Game.begin_play()`,
`Game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)` leaves `Game.state == Ids.STATE_PAUSED` and the
tree paused (today `playing`); a following `NOTIFICATION_APPLICATION_FOCUS_IN` leaves it `paused`. The
same with `NOTIFICATION_APPLICATION_PAUSED` from `playing`. Sent in `title` the state stays `title`; sent
in `reading` it stays `reading`.

### TEC-03 - Debug starts need a direct run of `house.tscn`, which has no screens (major, foundation, fix now)

**Where.** `scripts/core/main.gd`, `scenes/main.tscn` (root `Main`); `scripts/level/house_level.gd`
(`_start_direct_run()` lines 235-246, `apply_debug_start()`); README "Editing the house"; tech.md 7 and
11 step 11.

**Evidence.** `_start_direct_run()` adds only `Main.HUD_SCENE`. Title, Pause, Options, Note, Death, Escape
and the black cover live in `scenes/ui/screens.tscn`, which only `main.tscn` instances. In a direct run
`Game.open_note()` pauses the tree and nothing can call `close_note()`: the first note freezes the game for
good. PAUSE does the same. Death and escape show nothing and there is no TRY AGAIN. There are no options,
so the sensitivity slider is out of reach. The picture is full resolution and undithered (my own spec says
so), so the look and the frame rate seen there say nothing about the game. Choosing a preset means opening
the 288 KB house scene in the phone's inspector and typing a name into its root; a save then rewrites the
generated file. `apply_debug_start()` is public and already works on a level loaded by `Main`:
`test_integration_world.gd` `check_debug_start` calls it that way.

**Ruling.**
1. `Main` gets `@export_enum("start", "after_breakout", "armed", "finale") var debug_start: String =
   "start"`, set on the root of `scenes/main.tscn`.
2. When it is not `start`, every run `Main` starts (PLAY and TRY AGAIN) applies it: after the level is
   ready and right after `Game.begin_play()`, `Main` calls the level root's
   `apply_debug_start(StringName(debug_start))` if the root has that method. The title is untouched.
3. `scenes/main.tscn` gets a `Label` named `DebugLine` under `ScreenLayer`, drawn above the screens: top
   centre, 12 px from the top edge, the theme's small text at 60 % opacity, mouse filter ignore, processing
   always. While `debug_start` is not `start` it reads `DEBUG START: <preset>` in every state. It is hidden
   when it has nothing to show (TEC-04 gives it a second use).
4. The committed `scenes/main.tscn` keeps `debug_start` at `start`.
5. `HouseLevel.debug_start` and the direct run stay as they are, as a coder's sandbox, and stay ignored
   under `Main`. The README tells the owner not to play there (TEC-09).

**Acceptance.** In `test_integration`: (a) a fresh instance of `main.tscn` has `debug_start == "start"`
and `ScreenLayer/DebugLine` hidden. (b) With `main.debug_start = "armed"` and a run started with the
title's PLAY button, two frames after `Game.run_started`: `Inventory.has_item(Ids.ITEM_PISTOL)` is true,
`Game.get_flag(Ids.FLAG_STALKER_RELEASED)` is true, and `DebugLine` is visible and reads
`DEBUG START: armed`. (c) After a death and TRY AGAIN the pistol is in the inventory again. Today `Main`
has no such property and no such node.

### TEC-04 - Draw calls about twice the budget by count; no frame-rate or draw-call readout on the phone (major, foundation, fix now)

**Where.** `scenes/level/house.tscn`; `scripts/core/main.gd`, `scenes/main.tscn`; `assets/look/look.tres`;
`scripts/level/house_level.gd` (`prop_cull_m`); tech.md 9.

**Evidence.** My walk of the house scene and its sub-scenes: 625 `MeshInstance3D` visible at the start
(210 props, 167 shell pieces, 163 parts of interactables, 32 door parts, 33 stalker, 12 hazards, 7 player,
1 backdrop) and 242 hidden. By room: kitchen 74, study 65, master bedroom 64, child bedroom 60, living
room 55, cellar 54, utility room 48, bathroom 38, hallway 36, foyer 29, cellar stairs 17. There is no
`OccluderInstance3D` and no `visibility_range` in the scene (`prop_cull_m` is 0), the far plane is 30 m
in a house 22 x 14 m, and the horizontal field of view is about 100 degrees at 16:9. From one end of the
hallway most of the house is inside the view volume: **450 to 600 draws, plus the torch's shadow pass**.
tech.md 9 allows 250. Triangles are no concern (8816 of 25 000). This is a count, not a measurement: a
headless run draws nothing, and nothing in the project shows frame rate or draw calls. A phone of the last
five years may well draw this at 60 fps; nobody can know before the owner plays.

**Ruling.**
1. No geometry changes before the first play-test.
2. `Main` gets `@export var show_perf: bool = false`. While true, `DebugLine` (TEC-03) shows, refreshed
   twice a second, `fps <n>  draws <world>+<shadow>  objects <n>`: frames per second from the engine, and
   the draw calls of the visible pass, the draw calls of the shadow pass and the objects of the visible
   pass, all three from `WorldViewport`'s own render info. When both texts are shown they are joined by
   `  |  `, the debug start first. While false it costs nothing and shows nothing.
3. The budget line of tech.md 9 becomes: at most 600 draw calls in the world pass in the worst view, read
   on the phone; 60 fps on an iPhone 12 or newer, never under 30.
4. If it stutters, the owner changes one value at a time in this order and reads the line again:
   1. `assets/look/look.tres`: `target_rows` 360 -> 270 (240 is the lowest). If the fps does not move,
      the pixels are not the limit: put it back.
   2. `scenes/player/player.tscn`, node `Head/Camera/Viewmodel/TorchHand/Flashlight`: `use_cookie` off.
   3. `scenes/level/house.tscn`, root `House`: `prop_cull_m` 0 -> 12 (props farther than 12 m are not
      drawn; 210 of the 625 meshes are props). The 24 of my spec does nothing in a house 22 m long.
   4. The same `Flashlight` node: `cast_shadow` off (TEC-05). It changes the look most, so it is last.

**Acceptance.** In `test_integration`: with `main.show_perf = true`, 40 frames into a run `DebugLine` is
visible and its text matches `fps \d+  draws \d+\+\d+  objects \d+`; in the committed `main.tscn`
`show_perf` is false and the line is hidden. Today neither the property nor the node exists.

### TEC-05 - The torch's shadow cannot be switched off from the inspector (minor, player, fix now)

**Where.** `scripts/player/flashlight.gd` line 139 (`shadow_enabled = true` in the set-up code);
`scenes/player/player.tscn` node `Head/Camera/Viewmodel/TorchHand/Flashlight`.

**Evidence.** The script sets `shadow_enabled = true` every time it starts, so unticking the light's
shadow in the inspector does nothing. The torch is the only shadow caster and its shadow pass is the
first thing both this review and the art review would give up on a slow phone.

**Ruling.** `Flashlight` gets `@export var cast_shadow: bool = true`, next to `use_cookie`. The light
casts a shadow exactly when it is true. Default and committed value: true.

**Acceptance.** In the player tests: a player scene whose `Flashlight` has `cast_shadow = false` has
`shadow_enabled == false` after `_ready`; with the default it is true. Today there is no such property.

### TEC-06 - The `finale` debug start kills a standing player in under 3 s (minor, level, fix now)

**Where.** `scripts/level/house_level.gd` `_preset_finale()` lines 284-299; tech.md 7, row `finale`;
`scripts/test/test_integration_world.gd` `check_debug_start`.

**Evidence.** The preset stands the player 1.5 m inside `door_front` (7.95, 0, 8.3), facing the door, with
the torch on (`start_on = true`), and puts the stalker at `horseshoe_points[0]` = `patrol_hallway_2`
(11.4, 0, 3.2) in `patrol`: 5 m behind the player on the same floor. The integration log of the last
verification records the death at frame 170 (2.8 s), caused by the torch being seen. The code does what my
table says; the table is wrong.

**Ruling.** In `finale` the stalker is placed at `nest_point` (1.3, -2.6, 5.5, in the cellar) in `patrol`
with that point as its target. That is where the real game has it after the crowbar scene, which the
preset already marks as done (`nest_return_done`). The rest of the row stays. A player who does nothing
must still be alive 10 s later.

**Acceptance.** In `check_debug_start`, after `apply_debug_start(&"finale")` on a level loaded by `Main`:
the stalker is within 0.5 m of `Level.get_point(&"nest_point")`, and after 600 physics frames with no
input `Game.state` is still `playing` (today the player is dead by frame 170).

### TEC-07 - Test files at gdlint's 1000-line limit: the fix pass cannot add a check (minor, tests_tools, fix now)

**Where.** `scripts/test/test_foundation.gd` (1000 lines), `scripts/test/test_player.gd` (1000),
`scripts/test/test_level.gd` (992); the repo's `gdlintrc` (`max-file-lines: 1000`).

**Evidence.** `wc -l`. `gdlint` is clean today; one more line in either of the first two fails CI. The
acceptance checks of TEC-02 and TEC-05 belong in exactly those two files. (`test_playthrough_encounters.gd`
is at 998 and is being split by its own coder into `_late` and `_exit` files.)

**Ruling.** Before a check is added, each of the three files is split the way `test_ui.gd` and
`test_ui_screens.gd` already are: a second script of check functions that take the `TestCase`, run from the
same scene under the same test name, with the same check labels. New files:
`scripts/test/test_foundation_game.gd` (the checks on `Game`, `Controls`, `Settings` and `Main`),
`scripts/test/test_player_look.gd` (look, head and interaction checks), and `test_level.gd` moves checks
into the existing `test_level_spec.gd`. After the fix pass none of the three is over 900 lines and no
suite reports fewer checks than today (foundation 595, player 251, level 1304).

**Acceptance.** `wc -l` gives 900 or less for `test_foundation.gd`, `test_player.gd` and `test_level.gd`
(today 1000, 1000, 992); the three `TEST PASS` lines show at least 595, 251 and 1304 checks; `gdlint` and
`gdformat --check` stay clean.

### TEC-08 - The house scene is read and parsed again on every TRY AGAIN (minor, foundation, after the play-test)

**Where.** `scripts/core/main.gd` `_load_level()` line 125.

**Evidence.** `load(LEVEL_SCENE)` goes into a local variable on every load and nothing else holds the
scene, so each TRY AGAIN and each return to the title parses 288 KB of text with 326 sub-resources (168 of
them mesh arrays) again before it builds about 1800 nodes and bakes the navmesh. The time on a phone is not
known (budget: under 1.5 s). Here the whole integration suite, with several loads, takes 15 s.

**Ruling.** Only if the owner finds TRY AGAIN slower than 1.5 s: `Main` keeps the loaded house scene for
as long as the app runs and builds every later level from it.

**Acceptance.** Two frames after `Game.run_started` of a run started through `Main`,
`ResourceLoader.has_cached("res://scenes/level/house.tscn")` is true (expected false today: the only
reference ends with the load).

### TEC-09 - The README does not tell the owner how to play, set options, choose a debug start or tune (minor, docs, fix now)

**Where.** `projects/not-a-sound/README.md`.

**Evidence.** It has: open and run, the keyboard fallback, the export note, the test commands, the bus
rebuild, the layer tables and "Editing the house". It has no touch controls, no word on Options or look
sensitivity, no "what to try first", no list of tunables and no mention of `tools/run_tests.sh`. It still
says `test_integration` "lists the missing scenes as failures", and it tells the owner to run `house.tscn`
directly with `debug_start`, which is the trap of TEC-03.

**Ruling.** The README has these sections, in this order, with these facts.
1. **What it is.** Two lines. Play with headphones.
2. **Open and play in Xogot.** Open the folder `projects/not-a-sound`; the first open imports 78 images
   and 150 sounds, wait for it to end; press Play (main scene `res://scenes/main.tscn`); hold the phone in
   landscape. No sound: check the ringer switch and the volume. After the first open `git status` should
   show nothing changed; if it does, do not commit those files, report them.
3. **Controls.** The touch list of `docs/DESIGN.md` "Controls (two thumbs)", then the keyboard fallback
   line the README has today.
4. **Options.** Where: OPTIONS on the title, or PAUSE (top right) then OPTIONS. Rows: Look sensitivity
   0.5x-2.0x (default 1.0x; at 1.0x a drag across a quarter of the screen turns about a quarter turn),
   Brightness 0.5x-2.0x, Master volume 0-100 %, Noise ring on / off, Vibration on / off. Saved on the
   device in `user://settings.cfg`.
5. **What to try first.** Six steps: PLAY from the title; read the first note and close it; open one door
   with a hold (quiet) and one with a tap (loud) and watch the noise ring; torch off and on; get into the
   hall closet and out; PAUSE, OPTIONS, move Look sensitivity, RESUME.
6. **Debug starts.** Open `scenes/main.tscn`, select the root `Main`, set `Debug Start`, press Play. A
   table of the four presets and what each gives (tech.md 7 as amended). The line `DEBUG START: ...` at the
   top of the screen says one is active. Set it back to `start` and never commit another value. Do not
   play by running `house.tscn` by itself: it has no pause, note, death or options screens and its picture
   is not the game's.
7. **Frame rate.** `Show Perf` on `Main` and what the line means; the four steps of TEC-04, in order.
8. **Where the numbers live.** A table: the look (`assets/look/look.tres`: `target_rows`, `snap_rows`,
   `color_levels`, `dither_enabled`, `fog_density`, `ambient_energy`, `glow_energy`, `glow_range`,
   `flashlight_energy`, `camera_fov`, `camera_far`); look speed (`scenes/player/player.tscn` root,
   `look_deg_per_px` 0.18); the torch (the `Flashlight` node's exports); touch layout
   (`scenes/ui/touch_controls.tscn` root: `look_steal_px`, `min_side_inset_px`, `max_side_inset_px`,
   `min_top_inset_px`); the stalker (`scenes/stalker/stalker.tscn` root); sound
   (`scenes/audio/audio_runtime.tscn` root; `default_bus_layout.tres` is generated, do not edit it by
   hand); numbers shared by several parts (`scripts/core/balance.gd`); every text (`scripts/core/game_text.gd`).
9. **Editing the house.** Today's text, without the debug-start line, plus: `house.tscn` is the one file
   the engine wrote (`format=4`, 288 KB); change it only in the scene editor, never as text; it takes a
   while to open on a phone; do not run the builder.
10. **Tests and CI.** `tools/run_tests.sh <out_dir> [name]` runs the import and all 16 steps in about two
    minutes; it needs a desktop with Godot 4.4, `flock` and `timeout`; it is not needed on the phone. CI
    runs only `gdlint` and `gdformat --check`. A test scene run from Xogot is a thumb-driven sandbox. The
    sentence about missing scenes goes.
11. **Export note, bus rebuild, layer tables.** As today.

**Acceptance.** `grep -c` in `README.md` finds each of `Look sensitivity`, `Debug Start`, `Show Perf`,
`What to try first`, `prop_cull_m`, `run_tests.sh` and `format=4` at least once (today none), and finds
`until every package is merged` zero times (today once).

### TEC-10 - Sound ledgers in the repo hold dead signed links and session scratch paths (polish, sound_assets, after the play-test)

**Where.** `tools/sfx/ledger_doors_objects.json`, `ledger_feet.json`, `ledger_player_gun.json`,
`ledger_world.json`; `tools/sfx/README.md`.

**Evidence.** All four are tracked (0.72 MB together). They hold 197 signed download links whose expiry
stamps (1796713200 to 1796752800) all fall on 8 December 2026, so they are dead, together with flow and
session ids and absolute paths into this build session's scratch folder. The game never reads them
(`tools/.gdignore`). The pipeline's README still says the ledger records enough to download each file
again.

**Ruling.** Each ledger keeps, per clip, only what is needed to make the sound again: clip id, group,
prompt text, model, asked duration, treatment applied, credits spent. Link fields, flow and session ids
and absolute paths go. The pipeline's README loses the sentence about downloading again.

**Acceptance.** `grep -c "Expires=\|/tmp/claude" tools/sfx/ledger_*.json` prints 0 for every file (today
119 to 152 each).

### TEC-11 - `run_tests.sh` names this build session's lock path and needs Linux tools (polish, tests_tools, after the build session)

**Where.** `tools/run_tests.sh` line 35 (`SHARED_LOCK="/tmp/claude-0/s/197205128542/scratchpad/godot.lock"`).

**Evidence.** The script falls back to `${TMPDIR:-/tmp}/not-a-sound-godot.lock` when that folder is
missing, so a fresh clone works; the path is still a leftover of the build machine. It calls `flock` and
`timeout`, which a stock Mac does not have, without saying so. It must not change while coders of this
session share the lock through that default.

**Ruling.** After the build session: the default lock is `${TMPDIR:-/tmp}/not-a-sound-godot.lock`,
`GODOT_LOCK` still overrides it, and the script stops with one plain line and exit code 2 when `godot`,
`flock` or `timeout` is not found.

**Acceptance.** `grep -c "claude-0" tools/run_tests.sh` prints 0 (today 1).

## For the owner

Things only the phone can show, most important first.

1. **First open.** Open the folder in Xogot, wait for the import, press Play. Good: no red lines in the
   output panel, the title shows the dim foyer with a dot pattern, the menu answers the first tap. A world
   that is plain white, pink or black with red shader lines: copy the first line and report it; there is
   nothing to change on the phone.
2. **Look sensitivity.** OPTIONS, first row. Good: the slider is easy to catch and drag, and at 1.00x a
   thumb drag across a quarter of the screen turns you about a quarter turn. Change the slider to taste.
   If 2.00x is still slow or 0.50x still fast: `look_deg_per_px` on the root of
   `scenes/player/player.tscn` (0.18; try 0.24 or 0.14).
3. **Frame rate.** Tick `Show Perf` on `Main` in `scenes/main.tscn`. Stand at one end of the hallway
   with the bulb and the torch on and look along it. Good: fps 60, never under 30 anywhere, draws
   under 600. If not, follow the four steps of TEC-04 in order and tell us the numbers before and after.
4. **Leaving and coming back.** In play, open the app switcher or pull down the notifications, then
   return. Good: the pause screen is up, RESUME works, sound is back, nothing moves by itself.
5. **Edges and notch.** Hold the phone both ways round. Good: no button under the notch or the rounded
   corners, PAUSE reachable top right, a swipe up from the bottom edge does not throw you out at the first
   touch. On an iPad the buttons sit under the thumbs. Too close to an edge: `min_side_inset_px` (72) and
   `min_top_inset_px` (48) on the root of `scenes/ui/touch_controls.tscn`.
6. **Three fingers.** Walk with the left thumb, look with the right, and hold INTERACT with a third finger.
   Good: the stick does not jump and the view keeps turning. If a look drag starts buttons by mistake:
   `look_steal_px` (40) on the same node.
7. **Sound path.** Headphones on, ringer switch on silent. Good: the game still sounds. If it is silent
   until the switch is on ring, say so. Level: OPTIONS, Master volume.
8. **TRY AGAIN.** Die once and tap TRY AGAIN. Good: under a second and a half of black. Slower: say so
   (TEC-08).
9. **Fifteen minutes.** Play one long session. Good: the fps line stays where it began and the phone is
   warm, not hot. If it sinks: `target_rows` 270 in `assets/look/look.tres`.
10. **Smooth turning on a 120 Hz phone.** Turn slowly. Good: even motion. If it judders while the line
    reads 120 fps, say so: the view turns 60 times a second.
