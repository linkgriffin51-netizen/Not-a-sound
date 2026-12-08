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

### The second half: `test_playthrough_encounters`

`test_playthrough_encounters` (scene `scenes/test/test_playthrough_encounters.tscn`; cases 1-2 and the
shared helpers in `test_playthrough_encounters.gd` (class `PlaythroughEncountersTest`), cases 3-4 and
the death / RETRY checks in `test_playthrough_encounters_death.gd`, cases 5-6 in
`test_playthrough_encounters_late.gd`, case 7 in `test_playthrough_encounters_exit.gd`) plays against
the real, unscripted stalker. Nothing is forced: no state, no position, no flag. Each numbered case is
a fresh run (seed 20261208 + case number), started from the title by a real touch on BEGIN (case 1) or
from a debug start of tech.md 7 applied once the run is `playing` (`after_breakout`, `armed`,
`finale`); between cases the test goes back to the title (test setup, not play). It runs last in
`tools/run_tests.sh`; logs in `OUT_DIR/playthrough_encounters/case_<n>_<name>/` (the same
`sounds.tsv` / `events.tsv`), or on its own:

```
flock <lock> timeout 600 godot --headless --fixed-fps 60 --path projects/not-a-sound \
    res://scenes/test/test_playthrough_encounters.tscn -- --log-dir=<dir> [--case=<n>]
```

What the bot added for this half: `abort_when` (a callable that breaks off a walk - also used to press a
button at the moment a sprint is running), and once a second while the stalker is awake a `where:` line
(both positions and rooms, its state, its speed, the distance); the tension key and layer targets, the
heartbeat in 10 bpm steps and the ambience duck in 10 dB steps as they change; in `sounds.tsv` a sound
the runtime's end-state gate refuses is marked `(refused by the gate)`, and every sound record carries
where the stalker was (speeds are measured from those, or frame by frame). Aiming at the stalker
(`aim_at_stalker`) aims at its 1.5 m aim point (StalkerBase.AIM_HEIGHTS_M): close in, a point between
two aim points can sit outside the 4 degree cone.

How the bot plays it (what a careful player does): it lies low - hidden whenever the stalker comes
within a set path distance or into the spot's room, out again once it has gone - and moves only when
the stalker is far off on patrol; it crosses the hallway on a slalom round the creaky boards and the
glass with the torch off; it holds its breath only while the stalker inspects its own spot.

| Case | Start | What happens (numbers from the final run) | Checks |
|---|---|---|---|
| 1 waking | title, BEGIN by touch | utility room, kitchen, hallway to the bank (S1 stirs to each loud noise, the hasp 0.35 s after); the smash with the child's door shut; in the child's closet 3.55 s after; S2 cue by cue (blows, burst, startle only if not hidden, ambience duck, bulbs: kitchen at 5.5 s, hallway from 8.97 s - the 4 m rule), its feet by surface from where it is, the door shoved at 12.97 s; the S3 lesson in the closet (cue, tutorial, pulsing, inspected first, 3 s, close breath, palm, no gasp, tension and heartbeat), it leaves | S1, S2, S3, sound.md 7.2-8.3, 10 |
| 2 heard | after_breakout | lies low in the child's closet, crosses to the hall closet, waits until it is 12 m+ off and out of sight, sprints over the hallway glass (0.864, house-wide), in the hall closet 2.23 s later, unseen; it comes at alert speed (3.52 m/s peak, its rattle, tension level 1, heartbeat 81 -> 105 bpm), searches the hallway: the S3 lesson; it leaves | brief 6.2, 6.5, 6.7; sound.md 7.2, 8.1, 10 |
| 3 seen | after_breakout | at the hall closet with the torch off until it comes into view down the hallway, torch on, it senses the bot at 5.5 m, the bot gets in: it walks straight to the spot, tears it open 1.0 s later (`saw_hiding`, "It saw where you hid."), the death sequence | brief 5.5, 6.7, 7; sound.md 7.3 |
| 4 caught | after_breakout | seen in the open (chase from 10.7 m, its sting, shriek, snarls), the bot slams a door in its way (shoved), the kill at 4.2 m/s; the death sequence and the silence rule (nothing after the 0.9 s cut but the drone at 2.9 s, delayed sounds included), the death screen; TRY AGAIN by a real touch -> a clean new run (inventory, flags, doors, lights, pickups, the stalker dormant, beds and emitters, HUD) | brief 5.5, 9.4; sound.md 7.3, 9, 11; tech.md 3.4 |
| 5 armed | armed | draw / holster (0.4 / 0.3 s, HUD ammo); at menace 2 it heads for the study: drawn, torch on, facing the door - it shoves in, the chase, hit 1 (stagger 2.5 s, the tension out, the retreat cry, flight at 5.4-5.5 m/s); FIRE / RELOAD / PISTOL refused while sprinting; once it cowers in the cellar (27 m of path) a miss: shot 1.0, ear ring at 0.05 s, casing by surface at 0.5 s, ducks D2 (-12 / -6 dB, gone after 2.95 s); the retreat ends at once and it comes at chase speed (4.2 m/s); dry fire (0.10); the staged reload (0.25 out, in at 1.2, slide at 1.95, ready 2.2, reserve moved); hit 2 in the chase at 2.3 m; into the foyer closet drawn: holstered at once, silently, the gun refused inside; it cowers 20 s after the second hit and comes back with one click | brief 5.4, 6.1, 6.5, 6.6; sound.md 5, 8.1, 10, 12.2 |
| 6 light | after_breakout | the master bedroom light switched on while it patrols 12.6 m away: lured at once at quiet speed (2.6 m/s); the bot crouched in the dark at the hallway's east end - it passes 2.77 m away without sensing it; the bulb flickers with it 3.93 m away and bursts 1.50 s later; the lure search 8 s with no inspections; patrol; from the child's closet, once it walks off down the hallway, the bot steps into the doorway and puts the beam on its back (8.1 m): noticed 0.3 s + the 10 Hz sense tick later, the chase, the kill (`saw_light`) | brief 6.4; sound.md 8.1 |
| 7 way out | finale | creeps (crouched) into the dark living room's far corner out of its way, waits until it is far; board 1 in one hold (pry start 0.30 when the hold is recognised, strain at +0.15, free 0.90 at 3.0 s, menace 3, the board lands against the west wall 0.4 s later), back in the foyer closet 2.35 s after; the answer (stops at once, 3.0 s, an inhale, silent feet), then 3.8 m/s to the foyer, the search, its inspection of the closet with the breath held; boards 2 and 3 the same way; the deadbolt (0.20, 1.5 s), the drag (0.50, 2.0 s, cues), the step out; the escape screen (heading, run time, the door creak and line at 4 s, buttons at 6 s, nothing but rain), TITLE by a real touch | brief S7, S8, 9.4; sound.md 4.3, 10, 12.1 |

Not written yet: case 8, BEGIN to the escape in one run with the stalker loose.

Known: a lightning flash in flight when the level is left for the title leaks its timer and the shared
night materials at exit (`lightning_flash.gd` awaits `create_timer` in a coroutine of a node that is
freed); the test waits half a second after each case before going to the title so the runs end clean.
