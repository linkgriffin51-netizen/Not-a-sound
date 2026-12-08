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
