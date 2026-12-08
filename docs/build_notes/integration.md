# Build notes: integration (tech.md 11 steps 2-10)

The nine packages joined into one game, then independently verified and repaired. Specs in docs/specs
stay the source of truth. Commands run from the repo root (P = projects/not-a-sound); wrap every Godot
run in the shared `flock` and a `timeout` when several agents share the checkout.

## How to run everything

- All tests: `projects/not-a-sound/tools/run_tests.sh OUT_DIR [import|selftest|<id>]` - `--import`, the
  harness self-test, the nine package tests (`--fixed-fps 60`, test_level with `-- --strict`), then
  test_integration. Full pass rule per run (exit 0, `TEST PASS`, no failure string); verdict at the end.
- House builder (only before the first hand edit in Xogot):
  `godot --headless --path P res://scenes/tools/build_house.tscn -- --force --strict`. The committed
  house.tscn is byte-identical to its output (0 placeholders, 109 instances).
- Sound audit: `godot --headless --path P res://scenes/tools/audit_sfx.tscn -- --strict`.
- Smoke runs: `godot --headless --fixed-fps 60 --quit-after 600 --path P` (main scene) and the same with
  `--quit-after 300 res://scenes/level/house.tscn` (a direct run).
- Debug starts: open house.tscn, set the root's `debug_start` (`after_breakout`, `armed`, `finale`) and
  play the scene. Ignored when Main loads the house.
- Real frames on a machine without a GPU: tools/render/README.md (`render_<package>.gd`, xvfb + lavapipe).

## What the integration changed, by package

- player: seam 1, pistol.tscn instanced under `Head/Camera/Viewmodel/WeaponMount`; the torch starts ON
  (export `start_on`, brief 2.3). test_player item 6 checks it; item 12 skips the pistol's top_level
  soot dots (world decals on layer 1).
- ui / Main: seam 2, hud.tscn under `HudLayer`, screens.tscn under `ScreenLayer` in main.tscn; Main's
  `_add_ui` adds nothing when a layer already has a child.
- stalker: its tuning arrays are stored in stalker.tscn, so packing a scene that instances it (a hand
  save of house.tscn) writes nothing for them. Verification: an inspect cut short (shot, re-target,
  kill) now drops its pending palm-on-door and weight-shift sounds (`StalkerAudio.end_inspect`,
  `later(..., tag)`); test_stalker checks it (it fails without the fix).
- level: `_preset_after_breakout` releases the stalker before setting `bank_smashed`, so the preset
  no longer replays the breakout (which held every emitter until an `s2_emerged` that never came).
- audio_runtime: `fallback_groups` gains sound.md F4's two rows (`door_locked_rattle` -> `door_latch`
  +8 dB pitch 0.85; `ear_ring` -> `breath_pressure` -6 dB pitch 1.5). Both groups have files today, so the
  rows are standing rows only. test_audio_runtime checks the table against sound.md.
- test_integration (+ test_integration_world.gd): the full loop twice in one process against main.tscn,
  then the three debug starts as Main loads them (716 checks). Beyond tech.md 11 step 8: the HUD and
  gun flags at every gun step, the house as packages meet (room ids, doors on the door ray, prompts are
  GameText texts, front-door parts, porch), footsteps and a creak on the real floors, the cellar
  dark zone, a pistol hit on the real stalker (stagger, then retreat), emitters really sounding and the
  Rain bus at 0 dB / 1800 Hz on every start, nothing live after the death cut, only the escape rain
  after the escape fade, no noise event from the run-start sash, and a world identical to the first
  start on every retry and BEGIN.

## Checked on the joined game

run_tests.sh 15 of 15; audit strict 0 errors / 0 warnings, 116 groups, no missing file; gdformat --check
and gdlint clean on projects/ and templates/; the 600-frame main run and the 300-frame house run print no
failure string; every .tscn / .tres under P loads and every non-test scene instantiates in a SceneTree;
a fresh clone imports without changing a tracked file and passes the main run and test_integration.

## Open points for the directors

- Brief 6.3 against the manifest, both ways: no number differs. Shared groups to confirm (Sound
  Director): `door_locked_rattle` (0.30) serves door_study / door_front tried by hand and the back door
  inspect; the holster reuses `pistol_draw` (0.05, pitch 0.88, -3 dB); `window_rattle` (0.20) serves the
  window inspect and, through `Sfx.play` with no noise event, the run-start sash.
- tech.md 4.1's copy of the `fallback_groups` table still lists eight rows; sound.md F4 asks the
  Technical Director to add the two new ones (the code already has them).
- `finale` debug start, as tech.md 7 specifies it (menace 2, stalker patrolling from horseshoe point 0,
  player 1.5 m from door_front with the torch on): the stalker sees the light and kills a player who
  stands still in about 2.8 s (frame 170, `saw_light`). The preset follows the spec; a menace-3 or
  farther start would make it usable.
- GameText has no `PAUSED`, `SURE?`, `BACK`, `tap to close`; the death screen says "Time survived" where
  level_art says "You lasted" (exported strings in the UI meanwhile).
- Not implemented: P2 dazzle (level_art B5.3); P1 dressing listed in level.md; the stalker's P1
  doorway head dip.
- Export only (not Xogot): `Sfx` reads `res://assets/audio/sfx_manifest.json` with FileAccess. A future
  export preset must include `*.json` in its non-resource filter, or the game has no sounds.

## Not verified (needs a phone or ears)

Nothing has been opened in Xogot or run on a phone: shader translation on the device, the look tests
T1-T5, touch layout and safe areas on iPhone and iPad, frame rate, and every sound level, filter and
reverb (only routing, timing and noise events are tested headless). Listen first to the four clips the
sound coder named (ear_ring_01, door_locked_rattle_01, door_shove_01, cabinet_snap_01).

## Playthrough bot

`scripts/test/playthrough_bot.gd` (class `PlaythroughBot`) plays the real game (main.tscn: the real
house, player, gun and interactables) only through the player's controls: the stick and look drags of
`Controls`, the action buttons (press, hold, release), and real `InputEventScreenTouch` events for
screen buttons (BEGIN, closing a note). It never calls an interactable, door, inventory or the stalker,
never teleports and never sets a flag; it reads anything it likes to find its way. It follows the baked
navigation map (paths through closed doors are fine: it opens them), turns the view toward its next
corner, finds a standing spot for each thing (on the map, the body fits, within reach with a clear line,
crouching for low things), aims until the interaction system targets it, and records every
`Sfx.sound_played`, every `NoiseBus` event and the game's state changes. When it cannot do something
(stuck, no spot, cannot aim) that is a finding, and the test fails on it.

`test_playthrough_route` (scene `scenes/test/test_playthrough_route.tscn`; the route in
`test_playthrough_route.gd`, its checks split into `test_playthrough_checks.gd` (things in the house)
and `test_playthrough_body.gd` (footsteps, creaks, stamina, flashlight, hiding)) is the first half of
an end-to-end playthrough, seed 20261208.

Run it on its own (it also runs last in `tools/run_tests.sh`, logs in `OUT_DIR/playthrough_route/`):

```
flock <lock> timeout 600 godot --headless --fixed-fps 60 --path projects/not-a-sound \
    res://scenes/test/test_playthrough_route.tscn -- --log-dir=<dir>
```

`<dir>/sounds.tsv`: time, group, clip, position, bus, noise loudness - one line per sound, plus a
`NOISE <tag>` line per noise event (room, source). `<dir>/events.tsv`: game state, cues, objectives,
thoughts, tutorials, game flags, menace, the stalker's state, sub-step and room, the player's room, movement
state, flags, hiding, the interaction target and prompt, battery steps, every walk and every interaction
start and finish, and the bot's findings.

What it covers (590 checks): boot and BEGIN by a real touch, the run-start sounds and tutorials;
every room of both floors; every door both ways, slow and fast, opened and closed, with the timing of
the latch, creak and slam; every locked door tried (study, cellar padlock, front door boards, back
door, window); all nine drawers and the bathroom cabinet opened, emptied and closed both ways; every pickup,
the fourth battery refused (carry_full) then taken after a swap; all five notes read and closed by a
tap; every light switch both ways with the bulb and the room's lit state; all seven hiding spots
(enter, look round to the kind's yaw limit, peek, hold breath to the 7 s gasp, leave); the flashlight
(clicks, drain against the HUD battery and spare count, the swap, the dark zone gutter, glimmer and
relight); turn scuffs and stance rustles; sprint to winded with the pants, stamina and refill;
footsteps counted over measured lanes (tile walk, carpet crouch, wood walk / crouch / sprint, stairs
walk down and crouch up: group, loudness, step count, cadence), every creaky board and tread with its
loudness by gait, both debris patches walked and sprinted (0.864, house-wide), and every footstep of
the run checked against the specs' floor rectangles. The course of brief 2.1 in order up to the
crowbar: note_01 (the forced stir), note_02 (obj_chain), the bank (wind-up, smash 1.00 after 0.8 s,
key drop), S2 with its cues and obj_hide while hiding, the study key, the study (unlock, the deadbolt
key: menace 2, the pistol: draw, reload, holster), kitchen debris, the cellar in the dark, the crowbar
(obj_exit), and it stops at the front door with the Pry prompt.

How the stalker is held (the one test-only measure): it is really dormant until the bank; the smash
and the whole breakout play for real; once it leaves `breakout` the test forces `retreat` with a
duration of a day (`force_state` data key `duration`), so it flees to its nest and cowers, harmless
and deaf to anything below 0.85. The route makes no house-wide noise after that.

What it does not cover: anything with the stalker awake (S3 lesson, searches, chases, deaths, S6 at
the crowbar, the front door boards, deadbolt and escape: the second half); the gunshot; the pause
menu; the low-battery stutter and `tut_battery_swap`, `tut_hold_breath` (the torch never runs low;
breath is taught in the lesson); what anything looks or sounds like.
