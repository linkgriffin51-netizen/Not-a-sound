# Build notes: audio_runtime

Built, then independently verified and repaired. Specs in docs/specs stay the source of truth.

## What others rely on

- `Sfx` loads `scenes/audio/audio_runtime.tscn` as its child; reach it with `Sfx.get_backend() as AudioRuntime`
  and its Director with `get_director()` (children `mixer`, `ambience`, `tension`, `heartbeat`, `thunder`).
  Pools (real nodes): `Shots3D` 16, `Shots2D` 12, `Loops3D` 10, `Loops2D` 12, `Unpaused` 4.
- `Sfx.set_volume(handle, v)` sets the voice's whole level `v` (clip dB + offset), not an offset on top of
  the clip: pass `clip_db + offset` (player_breath.gd already does). `max_db` follows `v` (sound.md 1).
- `Sfx.stop(handle, fade)` fades one-shots as well as loops (needed for breath_fear's 0.08 s stop).
- 3D loops (`play_loop` / `play_loop_on`) take a `Loops3D` player; a loop that finds its pool full is
  refused with -1 and a warning, never stolen (10 slots: sound.md 9.2 has 5 loop emitters, plus the
  stalker's one breath loop).
- Twin buses `<B>.wall` / `<B>.floor` are created at start-up for the 7 buses of 3D manifest clips and
  appended after bus 16 (31 buses in a run). The 17 layout buses keep indices 0-16.
- Occlusion listener = `Game.player.get_feet_position() + 0.3 m`, else the current camera (World viewport).
- Ducks / rain / muffle listen to `Game.cue_fired`, `Sfx.sound_played`, `Game.state_changed`, the player's
  `hiding_entered` / `hiding_exited`, the spot's `tear_started` and `PFLAG_PEEKING` / `PFLAG_HOLDING_BREATH`.
- Tension reads `Game.stalker_state_changed`, the stalker's `sub_step_changed` and `get_inspected_spot()`;
  `get_director().tension.get_level()` is the 0 / 1 / 2 level (D4, settling).
- The run-start sash plays at `Level.get_by_id(&"window_utility")` (an Interactable or point of that id).
- Sorted group list: `Sfx.call(&"get_groups")` (engine name clash, see foundation.md).
- Audit: `godot --headless --path projects/not-a-sound res://scenes/tools/audit_sfx.tscn [-- --strict]`.

## Deviations from the spec

- Test split: `scripts/test/test_audio_runtime_spec.gd` (not in the tech.md 2 tree) holds the second half
  of the acceptance test, for gdlint's 1000-line limit; `test_audio_runtime.gd` preloads it by path.
- `scripts/test/test_foundation.gd` (foundation's file) check 12 now asserts the 17 layout buses at
  indices 0-16 and accepts more after them (director's ruling); nothing else in that file changed.
- Room layers are re-applied to `Level.player_room` on `run_started`: a reload's room change can arrive
  while the state is still `dead` / `escaped` (it is ignored then), which left a restarted run without beds.
- A tension layer whose group cannot start (cut file, no fallback, or full pool) is tried once per target
  change, not every frame (each try emits `Sfx.sound_played`).
- `prepare_stream` returns null and warns once for a file that does not exist.
- Hiding muffle glides in log frequency over `muffle_fade_s`. After the s6 pause, and on a key change at an
  unchanged level, the tension layers use `up_0_1` / `up_1_2` (sound.md names no fade for these).
- `escape_layers` is an export of the AudioRuntime root. Acoustic values are typed `int`.
- Per-voice `max_db` uses `v` without the occlusion (open-path) gain, as the formula is written.
- Extra exports beyond tech.md 4: `Director.leave_fade_s` / `leave_buses` / `sash_*` levels and delay /
  `death_drone_fade_*`, `Heartbeat.near_distance_m` / `falloff_m` / `quiet_states` / `vibrate_*`,
  `Thunder.incoming_lead_s`. Defaults are sound.md's; the test checks every one against sound.md.
- Audit severity: missing file = `[warn]`; unknown group or a referenced group that cannot play = `[err]`;
  only `--strict` turns errors into exit code 1. Nothing prints `ERROR:`.

## State at hand-over

- test_audio_runtime: 864 checks pass (fixed fps 60); a second `--import` changes nothing;
  test_foundation passes (595 checks) with the twins present.
- Audit (non-strict exit 0, strict exit 1): 13 manifest files missing (`amb_rain_01`, `tension_high_01`,
  `door_locked_rattle_01`, `flashlight_stutter_01`, `pipes_knock_01`, `stalker_breath_rattle_01`, seven
  stalker steps). Four referenced groups are silent with no fallback: `amb_rain`, `tension_high`,
  `door_locked_rattle`, `flashlight_stutter`. 36 groups are not yet referenced (packages still building).
- Commit 4bbde54 (the builder's work-in-progress checkpoint) also contains files owned by `interactables`
  (`scenes/interactables/door.tscn`, `scripts/interactables/door.gd`, `cellar_door.gd`) and two SP
  `.import` files. They were left as they are; their owners should review them.
- Not verifiable headless: audibility, the mix and the filters on the phone; the leave / run-start flow
  with the real `Main` and `house.tscn` (not built yet); settling and thunder in the real house;
  `Input.vibrate_handheld`.

## Groundwork before integration

- **Voices outliving the tree (fixed).** The engine shuts audio down without draining the playbacks
  the audio thread still holds, and headless runs are faster than real time, so every voice still
  sounding (or stopped moments before) at quit printed `ERROR: N resources still in use at exit`
  (AudioStreamPlayback* and their streams). `AudioRuntime` now handles `NOTIFICATION_PREDELETE`
  (the Sfx autoload frees it at teardown): `release_all_players()` stops every voice and pooled player
  and blocks until `RELEASE_WAIT_MS` (150 ms) of real time has passed since the last player was
  stopped, so the audio thread releases them. Nothing is waited for when nothing played lately.
  `main.tscn --quit-after 600` and `house.tscn --quit-after 300` (both `--fixed-fps 60`) are clean,
  5 runs out of 5 each; test_foundation's former exit-time error is gone as well.
- **Fading voices blocking a new level (fixed).** `SfxVoice.is_releasable()`: a voice that is fading
  out (`stopping`) or whose followed node is gone. When a pool has no free player, `_take_player`
  first takes the player of the quietest releasable voice of that pool; only then do the sound.md
  stealing rules apply among live voices (one-shots: oldest short, else oldest; live loops are never
  stolen and a full loop pool still refuses). So the loops of a level freed and re-created in one
  frame (Main on RETRY and on the way to the title) never refuse the new level's emitters or beds.
- **New check** `check_level_recreate()` (test_audio_runtime_spec.gd, after the death-cut beds): a
  level of 6 loop emitters, a loop following a node that is freed with the level, and 6 level-owned
  bed loops is freed and re-created three times in a row while playing; every loop must be sounding
  and not fading each time, and the director's room layers must keep playing. It fails on the old
  runtime (11 Loops3D and 8 Loops2D refusals). test_audio_runtime: 882 checks.
- test_level no longer needs its workarounds (`Sfx.stop_all(0.0)` after freeing each house, the
  250 ms real-time wait before quitting); both are removed and the test passes clean.
- Tests are written and run as foundation.md "Groundwork before integration" says
  (`run() -> bool` ending in `return true`; `tools/run_tests.sh OUT_DIR [name]`).
