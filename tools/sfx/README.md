# sfx_pipeline.py - sound-effect delivery for Not a Sound

Implements `docs/specs/sound.md` Appendix C. It needs Python 3, NumPy and `ffmpeg`/`ffprobe` with
libvorbis. It never generates anything and never spends credits. You generate with the ElevenLabs
tools, then record each result here. Never edit `assets/audio/sfx_manifest.json`.

Paths below: `P` = `projects/not-a-sound`, `T` = `python3 P/tools/sfx/sfx_pipeline.py`.
Raw downloads go to `/tmp/claude-0/s/197205128542/scratchpad/sfx_raw/<id>__<generation_id>.mp3`. This
folder does not survive a container reset; the ledger records enough to download each file again.

## Workflow for one batch

```sh
T init   P/tools/sfx/ledger_<batch>.json --batch <batch> [ids...] [--priority P0] [--category footsteps]
# for each clip: check credits (account_get_usage; stop below the floor), generate ONCE
# (sfx node, eleven_text_to_sound_v3, generations_count 1), then record it at once, even before it finishes:
T record P/tools/sfx/ledger_<batch>.json <id> --flow <flow_id> --node <node_id> --session <session_id>
# when creative_get_flow_run_status shows it completed (media[0] has generation_id and url; generations[0].price.credits):
T record P/tools/sfx/ledger_<batch>.json <id> --session <session_id> --generation <generation_id> \
         --credits <credits> --model eleven_text_to_sound_v3 --url '<media url>'
# if the generation failed or never started (check the status first; never repeat a call as a retry):
T failed P/tools/sfx/ledger_<batch>.json <id> --session <session_id> --reason "<what happened>"
T fetch   P/tools/sfx/ledger_<batch>.json          # download each url that has no raw file yet; exit 1 if any failed
T process P/tools/sfx/ledger_<batch>.json          # treat each new raw file and write P/assets/audio/sfx/...
T check   P/tools/sfx/ledger_<batch>.json          # group checks against every delivered clip
T status [--summary]                               # all 150 clips: file, duration, peak, format; by category/priority
```

Every command can be run again at any time. `record` is keyed by session id, so running it again updates the
attempt instead of adding one. `fetch` skips raw files that are already on disk. `process` skips attempts that
are already processed; to redo them, use `--force`, or name the ids (named ids are always processed again).
`check` recomputes its verdicts each time it runs. Commit the ledger after every batch.

Re-roll: generate once more and `record` the new session. The new session becomes a new attempt, and
`fetch`/`process`/`check` then use the latest attempt that has a generation id.

## Ledger (`P/tools/sfx/ledger_<batch>.json`)

```jsonc
{ "format": 1, "batch": "p0_a", "created_at": "...", "updated_at": "...",
  "manifest": null, "out_root": null, "raw_dir": null,   // null = real manifest, game folder, sfx_raw (set by init only for tests)
  "clips": [ { "id": "footstep_wood_01", "node_id": "...", "flow_id": "...",
      "status": "pending|generated|ok|left_out", "verdict": "<latest attempt>", "reason": "<latest attempt>",
      "attempts": [ { "n": 1, "session_id": "...", "generation_id": "...", "flow_id": "...", "node_id": "...",
          "model_id": "eleven_text_to_sound_v3", "credits": 5.0, "url": "...", "url_at": "...",
          "raw": "/tmp/.../sfx_raw/footstep_wood_01__<gen>.mp3", "raw_sha256": "...", "raw_bytes": 0,
          "fetch_error": "only while a download fails",
          "process": { "verdict": "ok|reroll|error", "reason": "...", "measure": {...}, "notes": [...],
                       "seam_tries": [...], "seam_after_encode": {...}, "output": "..." },
          "check":   { "verdict": "ok|reroll", "reasons": [...], "info": {...} },
          "verdict": "ok|reroll|failed", "reason": "..." } ] } ] }
```

Writes are atomic: the tool writes a temp file and renames it, holding a lock (`/tmp/sfx_ledger_*.lock`).
Attempts are never removed. A save that would remove one aborts.

Status: `pending` = no attempt recorded. `generated` = an attempt exists but is not ok yet: it is not
fetched or processed yet, or its verdict is `reroll`/`failed`. `ok` = the latest attempt passed `process`
(and `check`, if `check` has run). `left_out` = 3 attempts failed (the first generation plus two re-rolls) and the
latest one is not ok, or the clip was left out by hand (`T leave-out <ledger> <id> --reason ...`). When a clip
becomes `left_out`, the tool deletes its game file, so `Sfx` skips the clip and the section 13 fallbacks play.
To see what needs a re-roll, run `T status`. Its last lines list every `generated` clip whose verdict is `reroll`.

## Verdicts

| verdict / reason | meaning | do |
|---|---|---|
| `ok` | file written to the manifest path, all checks passed | nothing |
| `reroll` `silent: ...` | nothing above -50 dBFS | re-roll |
| `reroll` `second onset at Xs leaves Ys (< 0.15s)` | single-hit clip with a second hit too early to cut | re-roll |
| (note) `second onset ...: cut at Xs` | single-hit clip cut 10 ms before its second hit (still `ok`) | nothing |
| `reroll` `N onsets, expected a-b` | heartbeat 1-2, shutter/pipes knock 2-4, locked rattle 2-3 | re-roll |
| `reroll` `seam (80 and 100 ms): ...` | loop seam fails after both crossfades (sample step, slope step or head/tail RMS) | re-roll |
| `reroll` `seam after OGG round trip` | seam failed after encoding (nothing written) | re-roll |
| `reroll` `check: single low thud` | ambience one-shot: fewer than 2 onsets and loudest-100 ms centroid <= 250 Hz | re-roll |
| `reroll` `check: stalker step not heavier` | centroid not below the median of that surface's player steps | re-roll |
| `reroll` `check: voice centroid ...` | player-voice clip outside 0.7-1.4 x the median centroid of the nine (fewer if some are missing) | re-roll |
| `reroll` `check: buzz/stutter ...` | `flashlight_buzz` above -20 dB for less than 200 ms / `flashlight_stutter` for 80 ms or more | re-roll |
| `reroll` `check: tonal: ...` | drone has a spectral peak above 150 Hz more than 20 dB over the spectrum around it | re-roll |
| `reroll` `check: same as X (correlation ...)` | variation correlates > 0.9 with an earlier clip of its group (the second one is re-rolled) | re-roll |
| `failed` | generation failed (recorded with `failed`) | look at the status, then re-roll if nothing was made |
| `error` (process) | tool or ffmpeg error. The verdict stays empty and the reason holds the error | fix it, then `process <id>` |

A clip that `check` marks `reroll` keeps its game file until a new attempt replaces it.

`check` compares each clip in the ledger with every clip file that exists in the game, including clips from
other batches. It loads delivered files from disk; it does not use the stored numbers.

Drone check: the spec compares a peak against "the median of the spectrum". Measured against the median of
the whole spectrum, any non-tonal drone fails (brown noise scores 37 dB). So the verdict uses the median
within +/-1/6 octave of each bin, on a spectrum averaged over 8192-point Hann frames. Both numbers are
stored (`drone_peak.over_local_db`, `over_global_db`). Bins are only tested up to 1/6 octave below the
encoder low-pass (the highest bin within 40 dB of the global median, at most 16 kHz): Vorbis cuts near
16 kHz, and the flat noise just under the cut otherwise scored 25 dB "over" the dead band beside it.

Loop seam: the spec requires a sample step of at most 0.02 of peak. Bright, noisy loops such as rain can
fail this on a normal sample-to-sample step. `seam_tries[].channels[].step_percentile` and
`median_inner_step` show whether the seam step is unusual for that clip. Use them before you spend credits on a re-roll.

## Re-downloading a clip later

Raw files and urls expire, but the ledger holds `flow_id` and `session_id` for every attempt:

1. Call `creative_get_flow_run_status(flow_id, [session_id])`. It costs no credits. Take the `media[]` entry
   whose `generation_id` matches and copy its `url`.
2. Run `T record <ledger> <id> --session <session_id> --url '<new url>'`. This updates the same attempt.
3. Run `T fetch <ledger> <id>`, then `T process <ledger> <id>` if the game file is missing.

## Tests

- `T selftest`: unit tests on synthetic NumPy signals (trim, onset counting, second-onset cut, tail cut,
  crossfade, seam check, normalising, correlation, centroid, drone, group checks).
- Real file, no credits: the ledger
  `/tmp/claude-0/s/197205128542/scratchpad/sfx_selftest/ledger_selftest.json` was made with
  `init --manifest <test manifest> --out-root <scratch> --raw-dir <scratch>`. Its outputs go to scratch, not to the game.
