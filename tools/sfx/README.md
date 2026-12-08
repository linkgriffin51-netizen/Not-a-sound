# sfx_pipeline.py - sound-effect delivery for Not a Sound

Implements `docs/specs/sound.md` Appendix C as amended by Appendix E (rules E1.1-E1.6, treatments T1-T8) and
Appendix F (rules F1.1, F1.2, ring acceptance R1-R6, treatments T2b, T9-T12). It needs Python 3, NumPy and `ffmpeg`/`ffprobe` with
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
| `reroll` `N attacks (E1.4), expected a-b` | heartbeat 1-2, shutter/pipes knock 2-4, locked rattle 2-3 (attack count, E1.4) | re-roll |
| `reroll` `seam (80/100/120/160 ms): ...` | loop seam (E1.2) fails at every crossfade length | re-roll |
| `reroll` `seam after OGG round trip` | seam failed after encoding (nothing written) | re-roll |
| `reroll` `check: single low thud` | ambience one-shot: fewer than 2 onsets and loudest-100 ms centroid <= 250 Hz | re-roll |
| `reroll` `check: stalker step not heavier (E1.1)` | thump centroid (30-1100 Hz) not below the player median, or floor survival under -6 dB (debris: player median + 10 dB) | re-roll |
| `reroll` `acceptance: ...` | an Appendix E acceptance of the attempt's plan failed (`process.accept`) | see the ruling |
| `rejected` | a derived attempt (no credits) failed; it never counts as a failed generation | see the ruling |
| `reroll` `check: voice centroid ...` | player-voice clip outside 0.7-1.4 x the median centroid of the nine (fewer if some are missing) | re-roll |
| `reroll` `check: buzz/stutter ...` | `flashlight_buzz` above -20 dB for less than 200 ms / `flashlight_stutter` for 80 ms or more | re-roll |
| `reroll` `check: tonal: ...` | drone has a spectral peak above 150 Hz more than 20 dB over the spectrum around it | re-roll |
| `reroll` `check: same as X (correlation ...)` | variation correlates > 0.9 with an earlier clip of its group (the second one is re-rolled) | re-roll |
| `failed` | generation failed (recorded with `failed`) | look at the status, then re-roll if nothing was made |
| `error` (process) | tool or ffmpeg error. The verdict stays empty and the reason holds the error | fix it, then `process <id>` |

A clip that `check` marks `reroll` keeps its game file until a new attempt replaces it.

`check` compares each clip in the ledger with every clip file that exists in the game, including clips from
other batches. It loads delivered files from disk; it does not use the stored numbers.

Drone check (E1.3): averaged magnitude spectrum of 8192-point Hann frames; every bin from 150 Hz to
`f_top = min(16 kHz, encoder cut / 2^(1/6))` against the median of the bins within +/- 1/6 octave of it,
at most 20 dB. Both numbers are stored (`drone_peak.over_local_db`, `over_global_db`).

Loop seam (E1.2): per channel, the sample step and slope step at the seam must stay within
`max(0.02, 95th percentile)` of the steps inside the first and last 2205 samples; head/tail 50 ms RMS
within 3 dB; crossfades 80, 100, 120, 160 ms, first pass wins; same check after the OGG round trip.
`seam_tries[].channels[]` stores the step, slope, both percentiles and limits.

One-shots (E1.5, E1.6 as amended by F1.1): trim threshold `min(-50 dBFS, raw peak - 30 dB)`; cue groups
(`CUE_GROUPS` plus all single-hit groups) are high-passed first, the first onset is measured on that
signal, and the file starts exactly four envelope hops (440 samples) before the onset frame with a 5 ms
raised-cosine fade-in; then onset count and tail, peak -3 dBFS, no second high-pass. The first onset of the
file as written must be at 0.015 s or earlier; if not, the start moves later by (onset - 0.010 s) in whole
hops, at most twice. Other one-shots keep at most 2 ms of lead, faded in; every one-shot ends in a 20 ms
raised-cosine fade-out. `--params '{"cue_cut": "E1.6"}'` remakes the superseded E1.6 cut (only for the F1.2
comparison with an earlier E1.6 result).

## Appendix E pass (rulings, staged delivery)

```sh
T reopen  <ledger> <id> --ruling "E2 ..."         # left-out clip -> open again; every attempt kept, ruling recorded
T derive  <ledger> <id> --from N [M] --treatment T2 --accept '{"attacks":[2,3]}' --ruling "..."
                                                   # new attempt from earlier attempts (no credits)
T record  <ledger> <id> --flow F --node N --pass fixes            # node id, written before running it
T record  <ledger> <id> --session S --credits C --pass fixes --treatment T4 --accept '{...}' --ruling "..."
T process <ledger>   # pass attempts write to sfx_raw/staging/<id>__a<n>.<ext>, not to the game
T check   <ledger>   # group checks with the staged candidates in place of the game files
T promote <ledger>   # a candidate that passed process, acceptance and check replaces the game file;
                     # one that failed is closed, and the attempt that made the game file is live again
T leave-out <ledger> <id> --reason "..."          # the ruling's last step: the file is removed
```

Attempts of the pass carry `"pass": "fixes"`, a `plan` (`treatment`, `params`, `accept`, `ruling`) and, for
derived ones, `derived_from` (attempt numbers and generation ids). `status` prints the pass's credits.
A clip touched by the pass is never left out automatically, and a game file whose attempt was only
flagged by a group check is never removed automatically (E5.4).

Treatments (`--treatment`): `none` (normal steps), `T1` air shelf (`--params '{"shelf_db": -9}'`),
`T2` rattle cut, `T3` pipe assembly (`--from A B`), `T4` stutter cut, `T5` tick cut,
`T6` step layering (`--params '{"body": "<delivered stalker step>", "body_speed": 0.92}'`, `--from` the failed
attempts), `T7` voice tilt (`--from` the candidate attempts). T8 (ring fade) is applied when the plan has
`"t8_if_only_ring_fade_fails": true` and only `ring_fade` fails.

Acceptance keys (`--accept`, measured on the decoded output): `onsets`, `attacks` [lo, hi],
`attack_times` {times, tol}, `first_attack_max_s`, `loudest_attack_max_s`, `duration_s` [lo, hi],
`first_onset_max_s`, `env_max_within_s`, `raw_peak_min_dbfs`, `air_ratio_db` [lo, hi],
`body_share_min_db`, `env_after_max` {after_s, max_db}, `dynamic_min_db`, `no_frame_below` {from, to, db},
`ring_fade` {window_s, min_db}, `tail_m30` (E4.1), `rms_swing_min_db` (+ `rms_swing_win_s`).

## Appendix F pass (`--pass last_gaps`)

Same commands as the Appendix E pass; attempts carry `"pass": "last_gaps"` and `status` prints the credits
of each pass.

- F1.2 replacement rule: `process` accepts a staged cue candidate whose only failed acceptance is the first
  onset when the game file's first onset is later than 0.015 s and the candidate is at least 0.010 s
  earlier; its reason then reads `E1.6 not met: first onset X s`, and `status` keeps listing it.
- Treatments: `T9` rattle assembly (`--from A B`), `T2b` rattle cut (at most three attacks), `T10` ring
  reverse, `T11` struck ring cut, `T12` synthesised ring (`derive` without `--from`; no raw, no credits;
  `status` lists it as "synthesised - tell the owner"). T10-T12 use 30 ms fade-in / 150 ms fade-out.
- T8 once when only the named acceptances fail: `--params '{"t8_if_only_fail": ["ring_fade", "block_rise_max"]}'`
  (the E4.6 form `t8_if_only_ring_fade_fails` still works).
- New acceptance keys: `first_attack_loudest`, `env_window_drop` {ref, win, min_db, max_db},
  `split_xcorr_max` {at_s, max}, `block_rise_max` {block_s, from_i, max_db} (R4), `whine` {band, fp_min_hz,
  ratio, min_db} (R5, on the averaged spectrum of E1.3). R1-R6 together:
  `{"onsets": 1, "first_onset_max_s": 0.030, "no_frame_below": {"from": 0.05, "to": 1.0, "db": -30},
  "ring_fade": {"window_s": 0.3, "min_db": 10}, "block_rise_max": {"block_s": 0.25, "from_i": 3, "max_db": 2.0},
  "whine": {"band": [1500, 16000], "fp_min_hz": 3000, "ratio": 1.19, "min_db": -3.0}, "duration_s": [2.0, 3.0]}`

## Re-downloading a clip later

Raw files and urls expire, but the ledger holds `flow_id` and `session_id` for every attempt:

1. Call `creative_get_flow_run_status(flow_id, [session_id])`. It costs no credits. Take the `media[]` entry
   whose `generation_id` matches and copy its `url`.
2. Run `T record <ledger> <id> --session <session_id> --url '<new url>'`. This updates the same attempt.
3. Run `T fetch <ledger> <id>`, then `T process <ledger> <id>` if the game file is missing.

## Tests

- `T selftest`: unit tests on synthetic NumPy signals (trim, onset counting, second-onset cut, tail cut,
  crossfade, seam check, normalising, correlation, centroid, drone, group checks), and for every Appendix E
  and Appendix F rule and treatment one signal it must pass and one it must still reject; reopen and promote.
- Real file, no credits: the ledger
  `/tmp/claude-0/s/197205128542/scratchpad/sfx_selftest/ledger_selftest.json` was made with
  `init --manifest <test manifest> --out-root <scratch> --raw-dir <scratch>`. Its outputs go to scratch, not to the game.
