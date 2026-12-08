# NOT A SOUND - Sound Direction (v1.1)

Author: Sound Director. This document and `sfx_manifest.json` own every sound, the bus layout, the mix and
the audio behaviour rules. Mechanics, numbers and ids come from `brief.md` v1.1 (it wins on those); code
structure, APIs and who builds what come from `tech.md` v1.1 (it wins on those); positions come from
`level_art.md` v1.1 (it wins on those). Where this file names a mechanism it uses tech.md's words
(`Sfx.play_noise`, `SfxEmitter3D`, `RoomVolume`, cues) and only supplies names and values.
Appendix D lists what changed since v1.

The owner's standard: **nothing that would make a sound is silent.** The house is the instrument. There is
no music anywhere; every file is an ElevenLabs sound effect (`eleven_text_to_sound_v3`) listed in the manifest.

---

## 0. Ground rules

1. **Three kinds of call.** Every table below marks each sound as one of:
   - **EVENT** - `Sfx.play_noise(group, position, source[, loudness])`. The player hears it and the stalker
     can hear it. Every EVENT is a row of brief 6.3 and carries that row's loudness, nothing else.
   - **LAYER** - `Sfx.play(...)`. An extra clip that decorates an action at a fixed time offset (a latch
     before a creak, an end stop, a casing tail). It never emits a noise event.
   - **WORLD** - a sound of the stalker or the house (`Sfx.play`, `play_on`, `play_loop_on`, emitters).
     Manifest `noise_loudness` 0.
2. **No invented loudness.** The only loudness values in the game are those of brief 6.3 (v1.1 has rows for
   the turn scuff, `door_front` tried by hand and `back_door_utility`). A sound the player causes that has
   no row is a LAYER and emits nothing (brief 6.3). Three rules in this file change how often an existing
   footstep row fires, never its value: stair strides, the stop step and the sprint bump (3.1; flagged for
   the Game Director in Appendix B).
3. **Where sounds live.** Things the player does to the world are `3d` at the object (they pick up room
   reverb and occlusion). The player's own body and hand-held gear (breath, heartbeat, flashlight, pistol
   mechanics) are `2d`. Beds, tension and UI are `2d`. The gunshot and casings are `3d` at the muzzle / feet.
4. **Loudness honesty.** A sound that is louder to the stalker is louder to the ear. Clip `volume_db`
   starts from `20 x log10(noise_loudness) + 2 dB`, floored near -20 dB and trimmed by hand; section 12.3
   lists the result in order. The near-field rule of section 1 makes that level what the ear really gets
   at arm's length. Never reorder it when tuning: the player's ear is their noise meter. A LAYER is kept
   at or below the level of the EVENT it decorates.
5. **Offsets and variation.** A column headed "Clip dB" quotes the manifest `volume_db`. Every other
   "Level" / "Volume" value in sections 3-11 is an **offset** the caller passes to `Sfx` (`volume_db`
   argument) on top of the clip's own volume; "Pitch" is the `pitch` argument. Room-bed and tension tables
   give the layer's dB (those loops have clip volume 0). `Sfx` already avoids repeats inside a group and
   applies `pitch_random`; every footstep caller also adds a random +/-1.0 dB.
6. **One owner per sound.** Each table says, or Appendix A shows, which component plays a sound. No sound
   has two possible players (tech 4.12).
7. **Tunables.** Every number in this file that a script uses is an `@export` on the component that uses
   it, so the owner can tune by ear in Xogot. Bus volumes are tuned in the Audio panel.
8. **File delivery** (what the manifest values assume) is in Appendix C.

Group names in backticks below are manifest `group` values and the default values of the `sfx_*` hooks
(Appendix A lists every hook).

---

## 1. Bus layout

Build `default_bus_layout.tres` in exactly this order (a bus may only send to a lower index).

| # | Bus | Sends to | Volume (dB) | Effects, in slot order | Carries |
|---|---|---|---|---|---|
| 0 | `Master` | - | 0 | `AudioEffectHardLimiter`: `ceiling_db` -1.0, `pre_gain_db` 0.0, `release` 0.1 | everything; `Settings.master_volume` acts here |
| 1 | `World` | `Master` | 0 | [0] `AudioEffectLowPassFilter` (the hiding muffle): `cutoff_hz` 20500, `resonance` 0.5, `db` FILTER_12DB. [1] `AudioEffectCompressor`: `threshold` -10, `ratio` 3.0, `attack_us` 5000, `release_ms` 200, `gain` 0, `mix` 1.0 | parent of all diegetic sound |
| 2 | `Ambience` | `World` | 0 | none (its volume is ducked by code, 12.2) | 2D room beds, thunder, escape creak |
| 3 | `Rain` | `Ambience` | 0 | `AudioEffectLowPassFilter`: `cutoff_hz` 1800, `resonance` 0.5, `db` FILTER_12DB (rain heard through a roof; opened by code, 9.5) | `amb_rain` only |
| 4 | `Emitters` | `Ambience` | 0 | none | 3D positional ambience (`SfxEmitter3D`), house settling |
| 5 | `ReverbSmall` | `World` | -5 | `AudioEffectReverb` preset `small_hard` (2.1) | reverb sends from `RoomVolume`s |
| 6 | `ReverbMedium` | `World` | -8 | `AudioEffectReverb` preset `medium_soft` | reverb sends |
| 7 | `ReverbLarge` | `World` | -3 | `AudioEffectReverb` preset `large_stone` | reverb sends |
| 8 | `Footsteps` | `World` | 0 | none | player footsteps, creaks, scuffs, cloth |
| 9 | `Objects` | `World` | 0 | none | doors, drawers, switches, bulbs, pickups, hiding spots, bank, front door |
| 10 | `Gun` | `World` | 0 | none | shot, casings, pistol mechanics |
| 11 | `StalkerFeet` | `World` | +2 | none | stalker footsteps |
| 12 | `StalkerVoice` | `World` | 0 | none | stalker vocals, moving breath, body sounds, S1 stirs |
| 13 | `StalkerClose` | `Master` | +3 | none | its breath at the slats / behind the cellar door. Outside `World` on purpose: never muffled by hiding |
| 14 | `Body` | `Master` | 0 | none | player breath, heartbeat, flashlight, ear ring, death crack. Outside `World`: close and clear while hiding |
| 15 | `Tension` | `Master` | 0 | none | tension drones, stings, death drone |
| 16 | `UI` | `Master` | -6 | none | menus, note paper. The only unpaused bus |

Occlusion uses tech.md's **twin mode**: `wall_bus` and `floor_bus` stay empty, and the backend creates
`<B>.wall` and `<B>.floor` for the seven buses that carry 3D clips (`Footsteps`, `Objects`, `Gun`,
`StalkerFeet`, `StalkerVoice`, `StalkerClose`, `Emitters`), each sending to `<B>`. Total: 17 + 14 = 31 buses,
3 reverbs, 16 one-pole/biquad filters. Twin mode is required, not optional: it is what lets the S2 silence
duck emitters behind walls and keeps the `StalkerFeet` trim on footsteps heard through a door.

Values for the exports of the audio backend (names are tech 4.1's):

| Export | Value |
|---|---|
| `world_bus` / `ambience_bus` / `tension_bus` / `rain_bus` | `World` / `Ambience` / `Tension` / `Rain` |
| `unpaused_buses` | `[UI]` |
| `end_state_buses` | `[Tension, UI, Ambience, Rain]` (death drone; escape rain and door creak; menu taps) |
| `wall_bus`, `floor_bus` | empty (twin mode) |
| `wall_cutoff_hz` / `wall_gain_db` / `wall_filter_db` / `wall_resonance` | 1100 / -6 / FILTER_12DB / 0.5 |
| `floor_cutoff_hz` / `floor_gain_db` / `floor_filter_db` / `floor_resonance` | 420 / -2 / FILTER_24DB / 0.6 |
| `open_path_gain_db` | -2.5 |
| `hidden_cutoff_hz` | `{closet: 1400, locker: 1100, under_bed: 2200}` (2.3) |
| `hidden_cutoff_default_hz` / `peek_cutoff_hz` / `muffle_fade_s` | 1400 / 5200 / 0.35 |
| `ambience_fade_s` | 1.5 |
| `ducks` | rows D1-D6 of 12.2 |
| `rain_states` | the three rows of 9.5 |
| `escape_layers` | `{amb_rain: 0.0}` (9.5) |
| `fallback_groups` | the table at the end of section 13 |
| `near_boost_db` / `near_ceiling_db` | below (new in v1.1; Appendix B) |

The Director's children take their values from the sections named: tension (`tension_groups`,
`tension_levels`, `layer_targets`, `fade_s`, trims, `s6_pause_hold_s`, `sfx_sting`, `sfx_swell`) from
section 10; heartbeat from 7.2; house settling from 9.3; thunder from 9.4.

**3D voices and the near-field rule.** 3D players keep the engine's distance filter
(`attenuation_filter_cutoff_hz` 5000, `attenuation_filter_db` -24), `panning_strength` 1.0, and tech 4.3's
`unit_size = clamp(max_distance / 4, 1, 10)`. v1's global `max_db` 3.0 is replaced: with inverse-distance
attenuation the engine adds gain inside `unit_size`, so with one global cap every sound from loudness 0.30
to 1.00 arrived at the same +3 dB at arm's length, and a quiet cloth layer 0.4 m from the camera came out
louder than a walking step. Instead the backend sets `max_db` per voice, when it starts and whenever
`Sfx.set_volume` changes it:

`max_db = max(v, min(v + near_boost_db[bus], near_ceiling_db))`, with `v` = clip `volume_db` + caller offset.

| Bus (its twins use the same value) | `near_boost_db` | Meaning |
|---|---|---|
| `Footsteps`, `Objects`, `Gun` | 0 | the player's own sounds are never louder than "Clip dB + offset": inside `unit_size` the ear gets exactly the level of 12.3; beyond it distance attenuates as before |
| `StalkerFeet`, `StalkerVoice` | 6 | it still grows up to 6 dB louder as it comes inside half its unit distance: closeness stays audible |
| `StalkerClose`, `Emitters` | 3 | a drip, the fridge, the breath at the slats swell a little when the ear is next to them |

`near_ceiling_db` = 6.0 (no voice is boosted past +6 dB; a clip whose own level is higher keeps it).
`max_distance` in the manifest was chosen with these rules in mind; 2D clips carry `max_distance` 0.0 (ignored).

---

## 2. Reverb and muffling

### 2.1 Reverb presets (three buses, the maximum tech.md allows)

All three are wet-only (the dry signal travels on the clip's own bus).

| Preset / bus | Room size class | `room_size` | `damping` | `spread` | `hipass` | `predelay_msec` | `predelay_feedback` | `dry` | `wet` |
|---|---|---|---|---|---|---|---|---|---|
| `small_hard` / `ReverbSmall` | small tiled or metal rooms: tight, bright slap | 0.25 | 0.35 | 0.6 | 0.20 | 20 | 0.10 | 0.0 | 1.0 |
| `medium_soft` / `ReverbMedium` | furnished wooden rooms: short, dull | 0.40 | 0.75 | 0.8 | 0.15 | 25 | 0.10 | 0.0 | 1.0 |
| `large_stone` / `ReverbLarge` | bare concrete: long, dark, hollow | 0.80 | 0.50 | 1.0 | 0.05 | 60 | 0.25 | 0.0 | 1.0 |

### 2.2 Which room uses which (set on each `RoomVolume`; `reverb_bus_enabled = true`)

| Room id | Class | `reverb_bus_name` | `reverb_bus_amount` | `reverb_bus_uniformity` | Intent |
|---|---|---|---|---|---|
| `utility_room` | small_hard | `ReverbSmall` | 0.40 | 0.5 | small, hard, the rain rattles in it |
| `kitchen` | small_hard | `ReverbSmall` | 0.30 | 0.6 | tile slap, a little bigger |
| `bathroom` | small_hard | `ReverbSmall` | 0.60 | 0.7 | the wettest room upstairs; every step rings |
| `hallway` | medium_soft | `ReverbMedium` | 0.22 | 0.3 | close and dry, a wooden tube |
| `foyer` | medium_soft | `ReverbMedium` | 0.30 | 0.5 | bare boards, the liveliest wooden room |
| `living_room` | medium_soft | `ReverbMedium` | 0.16 | 0.5 | rug and sofa soak it up |
| `master_bedroom` | medium_soft | `ReverbMedium` | 0.14 | 0.4 | bed and rug |
| `child_bedroom` | medium_soft | `ReverbMedium` | 0.06 | 0.3 | carpet: nearly dead |
| `study` | medium_soft | `ReverbMedium` | 0.04 | 0.3 | books and paper: dead quiet, thick |
| `cellar_stairs` | large_stone | `ReverbLarge` | 0.35 | 0.6 | the stairwell announces whoever uses it |
| `cellar` | large_stone | `ReverbLarge` | 0.65 | 0.8 | every step, drip and breath hangs in the dark |

Reverb belongs to the room the **sound** is in (tech 4.4), so a door slammed in the bathroom rings like the
bathroom from anywhere. 2D clips get no room reverb by design.

### 2.3 Through doors, walls and floors; inside hiding spots

| Situation (tech 4.5 class) | Bus used | Low-pass | Gain | Reverb send | What the player should hear |
|---|---|---|---|---|---|
| Same room (`SAME_ROOM`) | clip's bus | none | 0 dB | the room's | full detail |
| Same level, reached through at most 3 open doors / archways; or between `cellar_stairs` and the one room joined to it at either end, through an open or broken doorway (`OPEN_PATH`) | clip's bus | none | -2.5 dB | source room's | clear, a little farther |
| Same level behind a wall or a closed / locked door (`BLOCKED`) | `<bus>.wall` | 1100 Hz, 12 dB/oct | -6 dB | none (dry) | dull thuds and murmurs: weight and rhythm survive, detail does not |
| The other level, anything more than one open doorway away (`OTHER_FLOOR`) | `<bus>.floor` | 420 Hz, 24 dB/oct | -2 dB | none | only the thump: feet through the ceiling, blows from below |
| Player inside a `closet` | `World` filter | 1400 Hz, 12 dB/oct | 0 | unchanged | the world through a slatted door |
| Player inside the `locker` | `World` filter | 1100 Hz | 0 | unchanged | boxed in sheet metal |
| Player `under_bed` | `World` filter | 2200 Hz | 0 | unchanged | open at the sides, least muffled |
| Peeking (any kind) | `World` filter | 5200 Hz | 0 | unchanged | "clearer sound" (brief 7) |

**The stairwell, stated exactly** (tech 3.5 `Level.get_acoustic`; the level of a position is decided by
its height, `FLOOR_SPLIT_Y`). `kitchen` <-> `cellar` is always `OTHER_FLOOR`, also after `door_cellar` is
broken: from the kitchen the thing in the cellar is thumps through the floor, and from the cellar the
kitchen is thumps through the ceiling. It is heard clearly (`OPEN_PATH`) only between `cellar_stairs` and
the room directly joined to it: a listener on the stairs hears the cellar and (door open or broken) the
kitchen; a listener in the cellar or in the kitchen hears whatever is on the stairs. This is wanted: the
stairs are the place where the two levels can hear each other. No exception is asked of tech. One
condition: the listener's level must be the level the player **stands on** (feet), not the height of the
camera - a standing player's eye in the cellar is at y -1.0, above the split at -1.3, and would count as
upstairs (Appendix B2, item 14).

The hiding filter glides over 0.35 s when entry finishes, when a peek starts / ends, back to 20500 Hz on
exit, and back to 20500 Hz when the stalker starts to tear the spot open (`tear_started`, 7.3). Never
muffled by hiding: `StalkerClose`, `Body`, `Tension`, `UI`. Occlusion and hiding stack (its footsteps in
the hallway while the player is in the bedroom closet pass both filters).

The opening of a door must be audible on everything behind it: reclassify at once on
`Level.door_state_changed` (tech 4.5), so the stalker's footsteps jump from dull to clear the moment a door swings.

---

## 3. Footsteps

### 3.1 Player: surface x movement state

Group = `footstep_<surface>` (hook `sfxp_footstep` = `footstep_`), EVENT at the feet, bus `Footsteps`.

| Surface | Group | Clips | Clip dB | Noise: `crouch_walk` / `walk` / `sprint` | Character |
|---|---|---|---|---|---|
| `carpet` | `footstep_carpet` | 3 | -18 | 0.024 / 0.08 / 0.192 | padded thump - the safe floor |
| `concrete` | `footstep_concrete` | 3 | -14 | 0.042 / 0.14 / 0.336 | dry, gritty, flat |
| `wood` | `footstep_wood` | 3 | -13 | 0.048 / 0.16 / 0.384 | hollow board thud |
| `tile` | `footstep_tile` | 3 | -12 | 0.054 / 0.18 / 0.432 | crisp hard tap |
| `stairs` | `footstep_stairs` | 3 | -10 | 0.066 / 0.22 / 0.528 | boxy, booming tread |
| `debris` | `footstep_debris` | 3 | -7 | 0.108 / 0.36 / 0.864 | brittle crunch of mixed rubble: plaster grit, glass, splinters (one material for all three patches, so the floor never lies) |

The manifest holds the `walk` loudness; the caller multiplies by the brief's factor. Three clips per
surface: the non-repeating pick never falls into A-B-A-B.

| State | Stride on the flat (m) | Stride on `stairs` (m, horizontal) | Interval flat / stairs (s) | Volume | Pitch | Layers on each step |
|---|---|---|---|---|---|---|
| `crouch_walk` | 0.7 | 0.333 = every tread, 12 steps a flight | 0.64 / 0.30 | -10 dB | 0.94 | `cloth_rustle` -4 dB, 0.08 s after the step (LAYER) |
| `walk` | 1.0 | 0.667 = every second tread, 6 steps | 0.45 / 0.30 | 0 dB | 1.00 | none |
| `sprint` | 1.5 | 1.0 = every third tread, 4 steps | 0.33 / 0.22 | +6 dB | 1.05 | `cloth_rustle` +3 dB, pitch 1.15, on odd steps (LAYER); exertion breath (7.1) |
| `idle`, `crouch_idle`, `hiding` | - | - | - | - | - | no steps; scuffs below |

Rules:

- **Stairs announce the player too.** Strides are measured horizontally and the 12-tread flight is 4.0 m
  long (level_art A1.4), so the flat strides would give 4 steps for 12 treads. On surface `stairs` the
  shorter strides of the table apply. Loudness per step is unchanged (0.22 x the gait factor).
- Alternate feet: odd steps pitch x 0.985, even steps x 1.015, on top of the clip's `pitch_random` 0.07.
- **No silent shuffling.** The stride accumulator is not cleared when the player stops. After a standstill
  of 1 s or more the first step lands at half a stride, so starting to move is heard at once.
- **The trailing foot lands.** When a `walk` or `crouch_walk` stops (horizontal speed under 0.2 m/s for
  0.12 s) with half a stride or more accumulated, that gait's normal footstep plays once (EVENT, its normal
  loudness) and the accumulator is set to 0. With less than half a stride nothing plays and the
  accumulator is kept.
- **Sprint stop.** When `sprint` ends by releasing the stick: `foot_scuff` +6 dB with the last step (LAYER).
- **Creaky hazards** (EVENT, the brief's own rows): the instant the feet enter a `creaky_board` or
  `creaky_tread` zone a step lands at once (tech 5.1: the first foot placed in the zone) and adds
  `creak_board` (0.08 / 0.30 / 0.45; -10 / 0 / +4 dB by state) or `creak_tread` (0.10 / 0.32 / 0.50; same
  offsets). One creak per crossing; the zone re-arms when the feet leave it; never twice within 0.5 s. The
  creak starts with the step and outlasts it (1.0 s clips). Standing still on a board is silent.
- **Stance change** (CROUCH, 0.25 s): `cloth_rustle`, EVENT 0.02. Crouching: pitch 0.95; standing: pitch 1.05.
- **Turning scuffs.** Standing (`idle` or `walk`), yaw change of 70 degrees or more within 0.6 s, cooldown
  1.2 s: `foot_scuff`, EVENT 0.02. By surface: `wood`, `stairs` pitch 1.0; `tile` pitch 1.1; `concrete`
  pitch 0.9; `carpet` -6 dB, pitch 0.8; on `debris` play `footstep_debris` at -8 dB instead, still 0.02.
  Crouched: `cloth_rustle` at 0 dB as a LAYER (a crouched turn makes no noise event, brief 6.3).
- **Bumping into the house.** When the player's slide collision normal opposes the velocity (dot product
  below -0.7) at 2.0 m/s or more, cooldown 1.0 s (walls, closed doors, solid props):
  - walking: `cloth_rustle` +6 dB at the chest and `foot_scuff` +2 dB at the contact point. LAYER: the
    brief has no row for it, so it emits nothing;
  - sprinting: the pending step lands at once - the current surface's footstep at +2 dB, pitch 0.8, as
    one ordinary `sprint` step (EVENT, sprint loudness), accumulator set to 0.
  A crouched player is too slow to bump.
- **Landing.** The brief has no jump or fall. If the player ever leaves the floor for 0.25 s or more, the
  landing plays the surface group at +4 dB, pitch 0.9, as one `sprint` step of that surface (brief 6.3).
  The last stair tread onto the cellar floor or the kitchen is an ordinary step of the new surface.
- Rugs are their own `carpet` surface (tech 4.7): crossing a rug edge changes the group on that step.

### 3.2 Stalker: the player tracks it by its feet

Group = `stalker_step_<surface>` (hook `sfxp_footstep` = `stalker_step_`), WORLD, at its feet, bus
`StalkerFeet` (+2 dB), `max_distance` 26-32 m so it carries across the house and through walls (2.3).
Its steps are deliberately unlike the player's: bare, wet, very heavy, with a claw tick - never a boot.
This stride table is the only one: level_art B3.3 plants a foot on every one of these sounds.

| Surface | Group | Clips | Clip dB |
|---|---|---|---|
| `wood` | `stalker_step_wood` | 3 | -5 |
| `tile` | `stalker_step_tile` | 2 | -5 |
| `carpet` | `stalker_step_carpet` | 3 | -8 |
| `concrete` | `stalker_step_concrete` | 3 | -5 |
| `stairs` | `stalker_step_stairs` | 2 | -3 |
| `debris` | `stalker_step_debris` | 1 | -3 |

The stride belongs to the speed it is moving at (tech 5.7 export `strides`), chosen so that the tempo
rises with the danger at every menace level - slowest to fastest: patrol, quiet, alert, chase, retreat.

| State and speed (brief 6.5) | `strides` key | Stride (m) | Interval at menace 1 / 2 / 3 (s) | Volume | Pitch | Tempo the player learns |
|---|---|---|---|---|---|---|
| `patrol` (1.5 / 1.8 / 2.1 m/s) | `patrol` | 0.9 | 0.60 / 0.50 / 0.43 | 0 dB | 0.92 | slow, heavy, unhurried = it does not know |
| `listen` (sub-step) | - | - | - | - | - | **the steps stop dead** = freeze |
| `investigate`, quiet speed (2.6 / 2.8 / 3.0) | `investigate` | 1.0 | 0.38 / 0.36 / 0.33 | +2 dB | 1.00 | brisk = it is coming to look |
| `investigate`, alert speed (3.4 / 3.6 / 3.8) | `investigate_alert` | 1.15 | 0.34 / 0.32 / 0.30 | +3 dB | 1.03 | quick and hard = it heard something loud |
| `search` | `search` | 0.9 | patrol tempo, in bursts: a few steps, 3-5 s between moves | -2 dB | 0.95 | a few steps, a stop, a few steps |
| `inspect` (sub-step) | - | - | one weight shift mid-way | -6 dB | 0.90 | silence beside you |
| `chase`, and `investigate` of a gunshot at chase speed (4.2 / 4.2 / 4.4) | `chase` | 1.0 | 0.24 / 0.24 / 0.23 | +6 dB | 1.08 | pounding = run or shoot |
| `stagger` | - | in place | 0.4-0.7 random | +2 dB | 0.85 | stumbling |
| `retreat` (5.5) | `retreat` | 1.2 | 0.22 | +4 dB | 1.12 | scrabbling, fast and fading away |

- On the stair ramp it steps every 0.45 m in every state (`stairs_stride_m`; about 9 steps down the
  flight) so that "the player hears every tread" (brief S6).
- Creaks: the instant its feet enter a creaky zone it lands a step with `creak_tread` (pitch 0.85, +3 dB;
  treads 3, 6, 10) or `creak_board` (pitch 0.85, +2 dB), both WORLD, once per crossing.
- Boards complain under it: on `wood`, a random 1 in 6 of its steps adds `creak_board` at -8 dB (WORLD).
- Fleeing (level_art `flee`): on every second `retreat` step one hand slaps the floor - an extra
  `stalker_step_<surface>` at -4 dB, pitch 1.25, 0.08 s after the step.
- Its feet are silent during the breakout walk (before S2 t = 7.0) and during the 3 s of `s6_stair_pause`.
- Through the floor: from the cellar its steps upstairs arrive on `StalkerFeet.floor` (420 Hz): thump,
  thump across the ceiling. From the kitchen or any ground-floor room its steps on the cellar concrete
  arrive the same way. Its steps are clear only one doorway away: on the stairs they are heard clearly
  from the kitchen (door open or broken) and from the cellar, and a player standing on the stairs hears
  it clearly in either room (2.3).

---

## 4. Doors and objects

Bus `Objects`, `3d`, positioned at the object. Times are seconds from the start of the action. The
component that owns the object plays its sounds (door, cellar door, front door, storage, light, pickup,
breakable, hiding spot), also when the stalker is the cause.

### 4.1 Ordinary doors

Every door has an exported `creak_pitch` so each one has its own voice and a shoved door can be told apart
by ear: `door_utility` 1.00, `door_kitchen_hall` 0.92, `door_bathroom` 1.12, `door_child_bedroom` 1.06,
`door_master_bedroom` 0.88, `door_study` 0.96. The creak is tied to the swing speed: a slow swing is a long
low groan (2.0 s clip), a fast swing is a short high squeal (0.6 s clip).

| Action | t | Group | Kind | Noise | Level / pitch |
|---|---|---|---|---|---|
| `slow` open (1.8 s) | 0.00 | `door_latch` | LAYER | - | -4 dB, 0.95 |
| | 0.10 | `door_creak_slow` | EVENT | 0.10 | `creak_pitch` |
| `slow` close (1.8 s) | 0.00 | `door_creak_slow` | EVENT | 0.10 | `creak_pitch` x 0.94 |
| | 1.70 | `door_latch` | LAYER | - | 0 dB (the latch catches) |
| `quick` open (0.35 s) | 0.00 | `door_latch` | LAYER | - | +4 dB, 1.1 |
| | 0.00 | `door_creak_fast` | EVENT | 0.45 | `creak_pitch` |
| | 0.35 | `door_latch` | LAYER | - | -6 dB, 0.7 (the leaf stops against the wall) |
| `quick` close (0.35 s) | 0.00 | `door_creak_fast` | LAYER | - | -4 dB, `creak_pitch` |
| | 0.30 | `door_slam` | EVENT | 0.55 | - |
| Locked, no key (`door_study`) | 0.00 | `door_locked_rattle` | EVENT | 0.30 | - |
| Unlock with `key_study` (1.0 s) | 0.00 | `door_unlock` | EVENT | 0.15 | - |
| Stalker shoves it (1.0 s, tech 6) | 0.00 | its footsteps stop; half a second of nothing | - | - | the gap is the warning |
| | 0.50 | `door_shove` + `door_creak_fast` (pitch 0.8 x `creak_pitch`) | WORLD | 0 | the bang is the location tell |
| Stalker bursts through in `chase` | 0.50 | `door_shove` (+4 dB, 0.9) + `wood_splinter` (-3 dB) | WORLD | 0 | - |

A slow action that is in progress is never cut off; the creak clip may run 0.2 s past the swing.

### 4.2 `door_cellar`

| Moment | Group | Played by | Kind | Noise | Notes |
|---|---|---|---|---|---|
| Player tries it while padlocked | `padlock_rattle` | cellar door | EVENT | 0.30 | 0.30 is enough to trigger an S1 stir - the door answers |
| S1 stir (8.2) | `stalker_stir`, then `padlock_rattle` -4 dB at +0.35 s | stalker | WORLD | 0 | the cellar door only moves on cue `s1_stir` |
| S2 breakout (8.3) | `cellar_blow`, `wood_splinter`, `cellar_door_burst`, `padlock_skitter` | cellar door, on the stalker's cues | WORLD | 0 | cue sheet in 8.3; nothing in the stalker package plays these |

### 4.3 `door_front` (the finale)

All played by the front door.

| Step | t | Group | Kind | Noise | Notes |
|---|---|---|---|---|---|
| Boards on, tapped without the `crowbar` | 0 | `board_pry_start`, pitch 0.8 | EVENT | 0.30 | a dull knock and creak of nailed wood, not a knob; with `think_boards` |
| Boards gone, tapped without `key_front_door` | 0 | `door_locked_rattle` | EVENT | 0.30 | with `think_deadbolt` |
| Pry, first hold of a board (progress 0) | 0.00 | `board_pry_start` | EVENT | 0.30 | once per board (brief S7) |
| | 0.15 | `board_pry_strain` | LAYER | - | pitch 0.90 -> 1.20 with progress; 0.08 s fade out on release or finish |
| Pry resumed on a part-pried board | 0.00 | `board_pry_strain` | LAYER | - | no noise event (brief 6.3) |
| Pry released early | 0.00 | `board_pry_start` -8 dB, pitch 1.25 | LAYER | - | the bar slips out of the gap |
| Board free (hold reaches 3.0 s) | 0.00 | `board_break_free` | EVENT | 0.90 | house-wide; duck D3 (12.2) |
| | 0.40 | `board_drop` | LAYER | - | at the board's rest pose against the foyer west wall (`board_rest_points`, level_art A2), where it is tossed |
| Deadbolt (1.5 s hold) | 0.00 | `deadbolt_turn` | EVENT | 0.20 | every hold begin; 0.08 s fade if released |
| Deadbolt released early | 0.00 | `door_latch` -6 dB, pitch 0.8 | LAYER | - | the bolt springs back |
| Drag open (2.0 s hold) | 0.00 | `front_door_drag` | EVENT | 0.50 | every hold begin; 0.08 s fade if released |
| Drag released early | 0.00 | `drawer_shut` -12 dB, pitch 0.6 | LAYER | - | the swollen door sags back |
| Cue `front_door_opened` | - | Rain bus opens (9.5); `emit_foyer_door_wind` ends | - | - | the storm comes in |
| Escape screen +4.0 s | - | `escape_door_creak` (audio director) | 2D | 0 | the last sound of the game |

`board_pry_strain` sits at -12 dB, under the pry start, because the stalker hears only the start.

### 4.4 Drawers and the cabinet

| Action | Drawers (`drawer_*`) | `cabinet_bathroom` | Kind | Noise |
|---|---|---|---|---|
| `slow` open (1.2 s) | `drawer_slide` | `cabinet_open` | EVENT | 0.06 |
| `slow` close | `drawer_slide`, pitch 0.95 | `cabinet_open`, pitch 0.92 | EVENT | 0.06 |
| end of a `slow` open or close, t = 1.15 | `drawer_shut` -14 dB, pitch 1.2 (the drawer meets its stop / seats) | none: the cabinet clip ends on its catch click | LAYER | - |
| `quick` open (0.25 s) | `drawer_yank` | `cabinet_snap` | EVENT | 0.30 |
| `quick` close | `drawer_shut` | `cabinet_snap`, pitch 0.92 | EVENT | 0.30 |

Empty drawers sound exactly like full ones (the brief wants them to cost noise for nothing).

### 4.5 Light switches and bulbs

Played by the light (`CeilingBulb`), the switch click by the switch.

| Moment | Group | Kind | Noise | Notes |
|---|---|---|---|---|
| Switch tapped | `light_switch` | EVENT | 0.05 | on: pitch 1.0; off: 0.9; a `burst` light's switch still clicks: 0.85 |
| Bulb `on`, idle | `bulb_flicker` at -10 dB every 5-11 s | WORLD | 0 | a lit room can be heard: faint filament buzz. Not between cues `s2_started` and `s2_emerged` |
| `light_bathroom` (the fluorescent tube, `flutter`) | `bulb_flicker` at -6 dB, pitch 1.2, on each 0.1 s dropout (every 3-7 s) | WORLD | 0 | replaces the random idle tick: the sound is on the visible dropout |
| `light_bathroom` switched on | `bulb_flicker` -6 dB, pitch 1.2, at t 0.0 and 0.25 | WORLD | 0 | the tube stutters into life |
| S1 stir, `light_kitchen` on | `bulb_flicker` -6 dB with its 0.15 s dip (`dip`) | WORLD | 0 | the stir is in the wiring too |
| Bulb dying (`start_dying`, 1.0-1.5 s) | `bulb_flicker` every 0.2-0.4 s, pitch 1.0 -> 1.3 | WORLD | 0 | "it is under this light" |
| Bulb bursts | `bulb_burst` | WORLD | 0 | `max_distance` 26 m: a location tell for the whole floor |

### 4.6 Pickups, notes, the bank

| Item | Group | Kind | Noise |
|---|---|---|---|
| `battery_01`-`battery_04` | `pickup_battery` | EVENT | 0.03 |
| `ammo_01`, `ammo_02` | `pickup_ammo` | EVENT | 0.03 |
| `pistol` | `pickup_pistol` | EVENT | 0.03 |
| `key_study`, `key_front_door` | `pickup_key` | EVENT | 0.06 |
| `crowbar` | `pickup_crowbar` (long scrape off the hooks) | EVENT | 0.25 |
| `note_01`-`note_05` | `note_pickup` (2D on `UI`, so the pause for reading does not cut it) | EVENT | 0.03 |
| Note closed | `ui_note_close` | 2D | 0 |
| Pickup refused (carrying 3 batteries) | `ui_tap`, pitch 0.7 | 2D | 0 |

`piggy_bank`: hold begin -> `cloth_rustle` +4 dB (LAYER, the arm goes back). Hold completes ->
`bank_smash` (EVENT 1.00); +0.45 s `key_drop` at the bank drop point (level_art C1; LAYER). Releasing
early is silent: nothing has moved yet.

### 4.7 Hiding spots

Played by the hiding spot unless a cell says otherwise.

| Kind | Enter | Exit | Noise (each) | Peek start (EVENT 0.04) | Peek end (LAYER) | Torn open by it (WORLD; timeline in 7.3) |
|---|---|---|---|---|---|---|
| `closet` | t 0 `closet_door`; t 0.30 `cloth_rustle` +4 dB (LAYER); t 0.55 `closet_door` -3 dB, pitch 0.93 (LAYER) | t 0 `closet_door` pitch 1.04; t 0.42 `closet_door` (LAYER) | 0.15 | `peek_creak` pitch 1.0 | `peek_creak` -6 dB, pitch 0.9 | T + 0.40: `wood_splinter` |
| `locker` | t 0 `locker_door`; t 0.42 `locker_door` -2 dB, pitch 0.9 (LAYER) | t 0 `locker_door`; t 0.36 `locker_door` (LAYER) | 0.30 | `peek_creak` pitch 1.3 | same | T + 0.40: `locker_door` +8 dB, pitch 0.7, with `door_shove` -3 dB, pitch 1.1 |
| `under_bed` | t 0 `under_bed_slide` | t 0 `under_bed_slide` pitch 1.08 | 0.05 | `cloth_rustle` +2 dB | `cloth_rustle` -4 dB | nothing breaks (it drops to all fours): the stalker plays two `stalker_step_<surface>` at +4 dB, T + 0.40 and T + 0.52 (its hands hit the floor) |

If the flashlight was on when entry starts: `flashlight_click` (LAYER) at t 0. The pistol auto-holsters
without a sound of its own (tech 5.5); the entry sound covers it.

### 4.8 Inspect props

`window_utility`: `window_rattle`, EVENT 0.20. `back_door_utility`: `door_locked_rattle` at pitch 0.8,
EVENT 0.30 (brief 6.3: it rattles against its bar; it can earn an S1 stir).

---

## 5. Gun

Bus `Gun`. The shot and casings are `3d` (they take the room's reverb: a boom in the cellar, a dead crack
in the study); mechanics are `2d`. There is no separate tail clip: the reverb buses carry the shot.

| Moment | t | Group | Kind | Noise | Notes |
|---|---|---|---|---|---|
| Draw (0.4 s) | 0 | `pistol_draw` | EVENT | 0.05 | pitch 1.0 |
| Holster (0.3 s) | 0 | `pistol_draw` | EVENT | 0.05 | pitch 0.88, -3 dB |
| Shot | 0.00 | `pistol_shot` (2 variations) | EVENT | 1.00 | +3 dB clip: the loudest thing in the game, meant to hit the limiter |
| | 0.05 | `ear_ring` (2D, `Body`) | LAYER | - | with duck D2 (12.2): for 2.5 s after firing the player hears less |
| | 0.50 | `casing_hard` or `casing_soft` at the feet | EVENT | 0.06 | by surface, below |
| Dry fire | 0 | `pistol_dry` | EVENT | 0.10 | - |
| Reload stage 1: magazine out | 0.00 | `reload_mag_out` | EVENT | 0.25 | the reload's one noise event; the gun leaves the frame by 0.3 s |
| Reload stage 2: magazine in | 1.20 | `reload_mag_in` | LAYER | - | heard off screen; not played if the reload was cancelled |
| Reload stage 3: slide snaps forward | 1.95 | `reload_slide` | LAYER | - | lands on the visible snap at 2.0 s (level_art B5.1); ready at 2.2 s |

Casing by floor surface: `wood` -> `casing_hard` pitch 0.90; `stairs` -> `casing_hard` 0.95; `concrete`,
`debris` -> `casing_hard` 1.00; `tile` -> `casing_hard` 1.10; `carpet` -> `casing_soft`.

A hit needs no impact clip: the answer is `stalker_stagger` (8.1) within the same frame. A miss is answered
by feet.

---

## 6. Flashlight

Bus `Body`, `2d` (it is in the player's hand). Played by the flashlight component.

| Moment | t | Group | Kind | Noise | Notes |
|---|---|---|---|---|---|
| Button released before 0.5 s: on | 0 | `flashlight_click` | EVENT | 0.04 | pitch 1.0 |
| Button released before 0.5 s: off | 0 | `flashlight_click` | EVENT | 0.04 | pitch 0.92 |
| Button with an empty battery | 0 | `flashlight_click` | EVENT | 0.04 | click only |
| Button held 0.5 s with no spare battery | 0.50 | `ui_tap`, pitch 0.7 (2D, `UI`) | LAYER | - | "nothing to swap": the refusal sound of the carry limit; the light then toggles on release with its normal click (tech 5.3) |
| Charge falls through 20 % | 0 | `flashlight_stutter` +4 dB | WORLD | 0 | marks the moment the beam drops to 55 % |
| Low battery (< 20 %): each dropout, every 2-5 s | 0 | `flashlight_stutter` | WORLD | 0 | weak dry tick: "battery" |
| Charge reaches 0 | 0 | `flashlight_die` | EVENT | 0.04 | dying click and fizz |
| Stalker within 7 m, light on | each forced dip | `flashlight_buzz` | WORLD | 0 | harsh buzz, -8 dB at 7 m -> 0 dB at 2 m: "it is near". One buzz per forced dip, on tech 5.3's own timer of 0.35-1.1 s; the faster 0.03-0.12 s visual flicker makes no sound. Must sound nothing like the battery tick |
| Battery swap (hold 0.5 s with a spare; 2.0 s) | 0.00 | `flashlight_cap` | EVENT | 0.10 | cap off; the swap's one noise event |
| | 0.55 | `battery_slide` | LAYER | - | old cell out, pitch 0.95 |
| | 1.10 | `battery_slide` | LAYER | - | new cell in, pitch 1.08 |
| | 1.55 | `flashlight_cap` | LAYER | - | cap on, pitch 1.1 |
| | 2.00 | `flashlight_click` | LAYER | - | only if the light is wanted on (it was on before the swap): the light returns |
| Entering the `dark_zone` with the light on (0.6 s gutter) | 0.0, 0.2, 0.4 | `flashlight_stutter` | WORLD | 0 | - |
| | 0.60 | `flashlight_die` | EVENT | 0.04 | then `think_dark_zone` |
| Button inside the `dark_zone` | 0, 0.15 | `flashlight_click`, `flashlight_stutter` | EVENT 0.04, WORLD | | click and a feeble glimmer |
| Leaving the `dark_zone` (auto relight) | 0 | `flashlight_click` | LAYER | - | pitch 1.05: the torch flares back |
| Death sequence +0.3 s | - | `flashlight_die` | LAYER | - | - |

---

## 7. Player body

Bus `Body`, `2d`, never muffled by hiding. Player breathing is built from single breath clips retriggered
by code (not loops), so the rate follows the game and a held breath stops it instantly. All nine voiced
clips (`pant_winded` x 2, `breath_fear` x 3, `breath_hold_in`, `breath_release`, `breath_gasp`,
`player_startle`) carry the same speaker description in their prompts so they are one person (Appendix C).

### 7.1 Breathing by exertion and fear

| Situation | Group | Rate | Level / pitch | Kind / noise |
|---|---|---|---|---|
| `idle`, `walk`, crouched, it is far | none | - | - | silent on purpose: the player is listening |
| `sprint`, stamina below 70 % | `pant_winded` | every second sprint step | -8 dB | LAYER |
| Winded (stamina 0), 4 s | `pant_winded` | once per second, 4 times | 0 dB | EVENT 0.20 each |
| Stamina refilling after a sprint | `pant_winded` | every 0.9 s slowing to 1.6 s | -8 dB fading to silence at 85 % stamina | LAYER |
| Stalker within 6 m, same level, not hiding (not in `dormant`, `stagger`, `retreat`) | `breath_fear` | every 2.6-3.4 s | -8 dB | WORLD, 0 |
| `hiding`, not holding breath | `breath_fear` | every 2.2-2.8 s | 0 dB, pitch 1.0 | WORLD, 0 (the brief's found meter handles discovery) |
| `hiding`, it is within 4 m | `breath_fear` | every 1.6-2.0 s | 0 dB, pitch 1.15 | WORLD, 0 |
| HOLD BREATH pressed | `breath_hold_in` | once | - | WORLD, 0; then no breath clips at all |
| Holding, breath <= 40 % (2.8 s left) | `breath_pressure` | one 3.0 s riser | 0 dB rising to +10 dB by empty | WORLD, 0; 0.15 s fade if released |
| HOLD BREATH released with breath left | `breath_release` | once | - | WORLD, 0 |
| Breath runs out | `breath_gasp` | once | - | EVENT 0.35; then the 2.0 s lockout with `breath_fear` every 1.2 s at pitch 1.35 |
| A chase ends without a kill, player not hiding | `breath_release` | once | -4 dB | WORLD, 0 |

One breath at a time: before every `breath_fear` retrigger the previous `breath_fear` voice is stopped with
a 0.08 s fade (`Sfx.stop(handle, 0.08)`). The clips are 2.0 s long; pitch 1.15 and 1.35 shorten the cycle
to 1.74 s and 1.48 s so the fast rates do not chop every breath in half.

### 7.2 Heartbeat

`heartbeat` is one beat, retriggered every `60 / bpm` s by the director's `Heartbeat` node with tech 4.9's
formula (`bpm = lerp(bpm_near, bpm_far, clamp((d - 1) / 9, 0, 1))`, d = distance to the stalker).

| Situation | Level | Pitch | Export (tech 4.9) |
|---|---|---|---|
| `hiding`, it is 10 m or farther (70 bpm) | -8 dB | 1.00 | `bpm_far` 70, `hidden_far_db` -8 |
| `hiding`, it is at the spot (140 bpm) | 0 dB (linear in between) | 1.08 | `bpm_near` 140, `hidden_near_db` 0, `near_pitch` 1.08 |
| while holding breath | +5 dB on top ("heartbeat louder") | - | `hold_breath_db` 5 |
| not hiding, it is within 8 m and not `dormant` / `stagger` / `retreat` (P1 extension) | -10 dB, same bpm rule | 1.00 | `open_db` -10, `open_range_m` 8 |
| otherwise | off | - | - |

P2 (brief 9.3): one 30 ms vibration per beat while it is within 6 m.

### 7.3 Fear reactions and death

- `player_startle` (P2): one involuntary gasp, cooldown 10 s, never while hiding. Only where it cannot
  mislead the ear about what the stalker heard: on the first S1 stir of a run (it is dormant), on cue
  `s2_burst` (it is deaf during the breakout), and 0.2 s after it enters `chase` (it already knows).
  Not on a bursting bulb: there it may still be unaware. Noise 0.

**Death in the open** (t = seconds after `player_died`; tech 3.4):

| t | Sound | Played by |
|---|---|---|
| 0.00 | `stalker_shriek` at its head, +3 dB | stalker |
| 0.30 | `flashlight_die` (LAYER) | flashlight |
| 0.55 | `death_crack` | stalker |
| 0.90 | **everything stops** (`stop_all_voices`, no fade; the gate closes) | audio director |
| 0.90-2.90 | 2.0 s of total silence, UI included | - |
| 2.90 | `death_drone` fades in over 1.5 s under the death line; buttons 1.5 s later | audio director |

**Death inside a hiding spot** (T = seconds after `tear_started`; tech `TEAR_RIP_S` 0.55, `TEAR_OPEN_S`
1.0; level_art B3.3 `tear_open`). The spot's sound is on the rip, not on the decision:

| T | What is seen | Sound | Played by |
|---|---|---|---|
| 0.00 | it lunges at the spot | `stalker_snarl` at its head; `stalker_breath_close` out in 0.1 s; the hiding muffle opens over 0.35 s; tension as `attack` | stalker; mixer |
| 0.40 | its hand lands on the door; the rip runs to 0.55 | the tear-open sound of 4.7 (`tear_delay_s` = 0.40) | hiding spot |
| 0.40, 0.52 | `under_bed` only: it drops to all fours | two `stalker_step_<surface>` at +4 dB | stalker |
| 0.55 | the front is open (`torn_open`) | `breath_gasp` (LAYER, no noise event) | player breath |
| 0.80 | its face comes in | `stalker_attack` | stalker |
| 1.00 | `Game.kill_player` | the open-death table starts at its t = 0 | - |

---

## 8. Stalker

All WORLD, noise 0, played by the stalker's audio component (`play_on(self)` for one-shots so they move
with it) unless a row names another owner. Vocals on `StalkerVoice` (inside `World`), except
`stalker_breath_close` on `StalkerClose`.

### 8.1 Sounds per state

| State | Feet (3.2) | Voice and breath | Body and world | Tension (10) |
|---|---|---|---|---|
| `dormant` | none | `stalker_breath_close` loop fixed 0.3 m above `stair_top_point` (just inside `door_cellar` on the stairs side; level_art C1: (5.5, 0.55, 0.1)), -4 dB: slow wet breathing audible within about 1.5 m of the door and dulled by it (`BLOCKED`: the source is on the ground level behind the padlocked door) | S1 stirs (8.2) | off |
| `breakout` | none until 7.0 s | first sound at 7.0 s: `stalker_inhale` +10 dB, pitch 0.85 | blows, burst, padlock (cellar door), bulbs (8.3) | off |
| `patrol` | slow, heavy | `stalker_click` every 4-8 s (3-6 s at menace 3), random | `creak_board` under it; `door_shove` on closed doors; bulbs die near it | off |
| `listen` (2.0 s) | **stop** | t 0.3 s `stalker_inhale` (long sniff) | t 0 `stalker_joint` (head turns) | off |
| the answer (S7: `listen` held 3.0 s, facing `door_front`) | **stop** | t 0.3 s `stalker_inhale` at +6 dB, pitch 0.9: one long inhale that carries from anywhere on the horseshoe into the foyer closet (`max_distance` 40 m) | t 0 `stalker_joint` | off |
| `investigate` | brisk | `stalker_breath_rattle` loop on it, -2 dB (0 dB at alert or chase speed); no clicks | doors, bulbs | level 1 |
| `search` | prowling | `stalker_breath_rattle` -4 dB; `stalker_hiss` every 5-9 s | `stalker_hand_drag` on half of its moves; `stalker_joint` on 40 % of its stops | level 1 |
| S6 search at the nest (`nest_paw`) | stops at each `nest_search` point | as `search` | while it stands at a `nest_search` point: `cloth_rustle` +10 dB, pitch 0.7, every 0.5-0.9 s at the nest (it rakes through the rags) | level 1 |
| `inspect` | stop; one weight shift | rattle loop out (0.8 s); `stalker_breath_close` loop on its head, 0 dB, 0.6 s in, 0.8 s out | t 0 `stalker_joint`; t 0.6 its palm lands on the door: `closet_door` -8 dB, pitch 0.7 (closet) or `locker_door` -10 dB, pitch 0.8 (locker), at the spot; under a bed: the weight shift only | silence if it is the player's spot |
| `chase` | pounding | entry: `stalker_shriek` + `sting_spotted`; then `stalker_snarl` every 1.6-2.6 s; breath loops off | `door_shove` + `wood_splinter` through doors | level 2 |
| chase lost -> `search` | - | `stalker_hiss` at once | - | level 1 |
| `attack`, player in the open | - | `stalker_attack` at the start of the 0.6 s grab | - | level 2 |
| `attack`, player hidden | - | `stalker_snarl` at T 0, `stalker_attack` at T + 0.80 (7.3) | the spot's tear-open sound (4.7) | level 2 |
| `stagger` | stumbling | `stalker_stagger` once (2.5 s), pitch 1.00 / 0.96 / 0.92 / 0.88 for hit 1 / 2 / 3 / 4+ ("it comes back worse") | - | cut in 0.4 s |
| `retreat`, fleeing | fast, fading; a hand slap on every second step (3.2) | `stalker_retreat` once, following it | doors | off |
| `retreat`, cowering at the retreat point (10-25 s) | none | `stalker_breath_rattle` loop at -8 dB; `stalker_retreat` at -10 dB, pitch 0.85, every 6-10 s: a player who walks in on it hears it before seeing it | - | off |
| back to `patrol` after `retreat` | - | one `stalker_click`: it is coming back | - | off |

Only one breath loop plays at a time. It is never silent while it can hurt the player, except on purpose:
`listen`, the answer, the half second before a shove, and the 3 s of `s6_stair_pause`.

### 8.2 S1 - it stirs (menace 0)

Trigger: any player noise of loudness 0.30 or more (cooldown 10 s), and once, forced, 0.6 s after
`note_01` is closed. Played by the stalker. t 0: `stalker_stir` (random of thump / drag / groan),
positioned 1.4 m below `stair_top_point` (level_art C1: (5.5, 0.55, -1.6), under the doorway on the cellar
level) - so it classifies as `OTHER_FLOOR` and arrives on the `.floor` twin as a blow from under the
kitchen. t 0.35: `padlock_rattle` at the hasp (`door_cellar`'s focus point), -4 dB. If `light_kitchen` is
on it dips and ticks (4.5). First stir of a run also fires `player_startle`. For 8 s after a stir no
`house_settle` plays (9.3): the answer must not be confused with the house.

### 8.3 S2 - breakout cue sheet (t = seconds after `bank_smash`)

| t | Cue | Sound | Played by | Where | Level |
|---|---|---|---|---|---|
| 0.0 | `s2_started` | `bank_smash` (EVENT 1.00) | breakable | the bank | - |
| 0.0-0.3 | | `Ambience` bus to -50 dB (D1); every `SfxEmitter3D` stops with a 0.3 s fade; idle bulb ticks held; tension off; house settling and thunder held | audio director; emitters; lights | - | - |
| 0.45 | | `key_drop` | breakable | bank drop point | - |
| 0.0-2.5 | | **deliberate silence**: only what the player does is audible | - | - | - |
| 2.5 | `s2_blow_1` | `cellar_blow` | cellar door | kitchen face of `door_cellar` | 0 dB |
| 4.0 | `s2_blow_2` | `cellar_blow` + `wood_splinter` | cellar door | same | +2 dB, pitch 0.94; splinter 0 dB |
| 5.5 | `s2_burst` | `cellar_door_burst` | cellar door | same | - |
| 5.5 | | `player_startle`; `light_kitchen` starts dying (`bulb_flicker`) | player; light | - | - |
| 5.75 | | `padlock_skitter` | cellar door | where the padlock comes to rest (level_art C1) | - |
| 6.5 | `s2_light_burst` | `bulb_burst` | light | `light_kitchen` | - |
| 7.0 | `s2_emerged` | `stalker_inhale` (+10 dB, pitch 0.85): its first sound, and it must reach the bank 15 m away | stalker | its head, in the doorway | - |
| 7.0-11.0 | | `Ambience` returns over 4.0 s; emitters restart with a 4.0 s fade in; `tension_low` in (investigate) | audio director; emitters | - | - |
| 7.0 on | | `stalker_step_debris` across the splinters, then tile, then wood; `stalker_breath_rattle` | stalker | on it | - |
| ~10-11 | | `light_hallway`: `bulb_flicker` for 1.5 s, `bulb_burst` | light | bulb | - |
| >= 12 | | `door_shove` on a closed door in its way (door); search sounds; the hide (7.1, 7.2) | door; stalker | - | - |

From 7.0 it walks to its first target: the loudest player noise of 0.30 or more made since the smash, or
the bank if there was none (brief S2). The rows after 7.0 describe the quiet case.

### 8.4 S6 - nest return

`pickup_crowbar` (EVENT 0.25) -> cue `s6_started`: `tension_swell`; its footsteps overhead turn and come
(heard on `.floor`). Cue `s6_stair_pause`: for 3 s it makes **no sound at all** - no steps, no breath loop,
no clicks - and `tension_low` fades to silence in 0.5 s. Then the descent: `stalker_step_stairs` every
0.45 m at +2 dB with `creak_tread` on treads 3, 6 and 10; `tension_low` returns. In the cellar:
`stalker_step_concrete` (3 clips), the rattle loop (`max_distance` 22 m: it reaches every corner of the
cellar), the 12 s search at the nest with hisses and the rag pawing of 8.1. In the dark its feet and
breath are the only way to place it, so nothing else may mask them: no house settling and no thunder
while the player and the stalker are both on the cellar level.

---

## 9. Ambience

All noise 0. Three sources (tech 4.8).

### 9.1 Room beds (2D loops; `RoomVolume.ambience_layers`: group -> dB)

Two room-tone classes and the rain. `amb_rain` plays on the `Rain` bus (low-passed: rain through a roof).

| Room id | Bed class | `amb_roomtone_house` | `amb_roomtone_cellar` | `amb_rain` | Sonic identity (with 9.2) |
|---|---|---|---|---|---|
| `utility_room` | upstairs | -20 | - | -10 | rain hard on the window, water heater ticking |
| `kitchen` | upstairs | -18 | - | -18 | fridge hum and shudder, dripping tap |
| `living_room` | upstairs | -20 | - | -20 | wind moaning in the chimney |
| `foyer` | upstairs | -20 | - | -12 | wind through the door boards, rain on the porch roof |
| `hallway` | upstairs | -16 | - | -28 | the house settling, close and dry |
| `bathroom` | upstairs | -20 | - | -22 | tap drip, pipes knocking, the tube light stuttering |
| `child_bedroom` | upstairs, dead | -30 | - | -34 | near silence |
| `master_bedroom` | upstairs | -20 | - | -18 | a loose shutter rattling and knocking outside |
| `study` | upstairs, dead | -24 | - | absent | dead quiet, thick: no rain, no emitters, almost no reverb |
| `cellar_stairs` | transition | -26 | -22 | -36 | the rain falls away tread by tread |
| `cellar` | cellar | - | -14 | absent | furnace hiss and tick, slow drip, the house heard through the floor |

Layers crossfade over 1.5 s on `Level.player_room_changed`.

### 9.2 Positioned emitters (`SfxEmitter3D`, bus `Emitters`, occluded and reverberated like any voice)

Sixteen nodes. **Positions are level_art C1's**, looked up by node name; the "Where" column only says in
words what stands there.

| Node name | Room | Where | Group | Mode | Interval (s) | `volume_db` |
|---|---|---|---|---|---|---|
| `emit_utility_rain_window` | `utility_room` | on the glass of `window_utility` | `amb_rain_window` | loop | - | 0 |
| `emit_utility_heater` | `utility_room` | water heater tank | `metal_tick` | interval | 3-9 | 0 |
| `emit_kitchen_fridge` | `kitchen` | fridge | `amb_fridge_hum` | loop | - | 0 |
| `emit_kitchen_fridge_shudder` | `kitchen` | fridge, the same point | `fridge_shudder` | interval | 50-110 | 0 |
| `emit_kitchen_tap` | `kitchen` | sink tap | `tap_drip` | interval | 2.5-6 | 0 |
| `emit_living_chimney` | `living_room` | mouth of the fireplace | `amb_wind_chimney` | loop | - | 0 |
| `emit_foyer_door_wind` | `foyer` | on the boards of `door_front` | `wind_boards` | interval | 5-12 | 0 |
| `emit_foyer_porch_rain` (new) | `foyer` | under the ceiling just inside `door_front`: level_art C1's reserved place `anchor_porch_rain` (7.95, 8.0, 2.4) | `amb_rain_window` | loop | - | -6 |
| `emit_hallway_settle_a` | `hallway` | ceiling, one third of the way from the kitchen end | `house_settle` | interval | 14-32 | -4 |
| `emit_hallway_settle_b` | `hallway` | ceiling, two thirds of the way | `house_settle` | interval | 14-32 | -4 |
| `emit_bathroom_tap` | `bathroom` | basin tap | `tap_drip` | interval | 1.8-4 | +2 |
| `emit_bathroom_pipes` | `bathroom` | west wall behind the basin | `pipes_knock` | interval | 14-40 | 0 |
| `emit_master_shutter` | `master_bedroom` | east wall at the window, inside the room | `shutter_knock` | interval | 2-9 | 0 |
| `emit_cellar_furnace` | `cellar` | furnace mouth | `amb_furnace_hiss` | loop | - | 0 |
| `emit_cellar_furnace_tick` | `cellar` | furnace body | `metal_tick` | interval | 1.5-5 | +2 |
| `emit_cellar_drip` | `cellar` | on the floor under the leaking pipe at the north wall | `cellar_drip` | interval | 3-7 | 0 |

- Every emitter: `stop_on_cue` = `s2_started` (`stop_fade_s` 0.3), `resume_on_cue` = `s2_emerged`
  (`resume_fade_s` 4.0): the S2 silence (tech 4.11).
- `emit_foyer_door_wind` also ends for good on cue `front_door_opened` (0.5 s fade): with the door open
  there are no gaps left to whistle through, and the open rain takes over (Appendix B asks for this).
- `emit_foyer_porch_rain` is the foyer's "rain on the porch roof" (brief 3.1): the same window-rain loop,
  6 dB down, heard overhead at the front door. No new clip.

`child_bedroom`, `study` and `cellar_stairs` have no emitters, by design. The furnace pair is the audio
beacon for the tool wall (`max_distance` 16 m: audible from the stair foot); the drip marks the way back
toward the stairs. Lit ceiling bulbs buzz (4.5). There is no clock: the brief gives every room its voice
already, and a regular tick would mask the footsteps the player lives by.

### 9.3 Random one-shots: the house settling

Group `house_settle` (2 variations: a slow timber creak, a sharp dry timber pop), 3D on `Emitters`.
Export names are tech 4.8's.

| Rule | Value | Export |
|---|---|---|
| Interval | random 18-45 s; the first not before 20 s of run time | `settle_interval_s`, `settle_first_after_s` |
| Position | a random point of a room adjacent to the player's, 2.4 m above its floor (cellar: 2.0 m) | `settle_height_m`, `settle_height_cellar_m` |
| Level | -3 to +3 dB random on the clip's -10 dB | `settle_level_db` |
| Only while | tension level 0, game state `playing` | - |
| Never | between `s2_started` and `s2_emerged`; during the 25 s after `first_search_ended` (S4: true quiet); while the player hides; while player and stalker are both on the cellar level; within 6 m of the stalker (its position must stay honest); within 8 s after an S1 stir | `settle_quiet_after_search_s`, `settle_stalker_clear_m`, `settle_quiet_after_stir_s` (new) |

These are creaks and cracks of timber, never a thud: through a wall the stalker's feet are dull thumps
(2.3) and before S2 a random thump would pass for an S1 stir. The same holds for every emitter one-shot:
the shutter rattles and knocks twice, the pipes clunk three times, the drips plink - no ambience clip is
a single low thud (Appendix C checks it). The player may wonder "was that it?" about a creak, but its real
sounds stay unmistakable.

### 9.4 Thunder (P1)

`thunder_roll` (1 clip, 4.0 s, `pitch_random` 0.10, 2D on `Ambience`, -6 dB with +/-2 dB random): every
45-80 s while `playing`, 0.3 s after cue `thunder_incoming`; the 4 s roll is the brief's hearing mask
(tech 4.10 exports `interval_s`, `level_db`, `quiet_after_search_s` 25). Never during S2, never in the
25 s of S4, never while both are on the cellar level. No ducking: thunder is allowed to cover things -
that is the opening it gives the player. Thunder runs only in play. The title screen has no lightning
(level_art v1.1 lights it with a steady glow), so no title thunder is needed and none plays.

### 9.5 Game states, transitions and the rain filter

| State / moment | Audio |
|---|---|
| `title` | beds and emitters of the room the title camera stands in (`foyer`: rain, porch rain overhead, wind gusts through the boards); no tension, no thunder; UI sounds |
| Leaving a run or the title: Begin, Try again, Play again, Restart, Quit to title (`run_requested` / `title_requested`) | every voice on `World` and `Body` fades out over 0.3 s (not cut: no clicks on the wind loop or on a tail); the death drone fades out over 0.5 s; all ducks released; `Rain` filter back to 1800 Hz and 0 dB. The room beds are not stopped: they keep playing through the fade to black and crossfade over 1.5 s to the first tracked room of the new scene - there is never a gap in the rain |
| Run start, 0.3 s after `run_started` | the sash drops shut behind the player (brief 1, the way in): `door_slam` -6 dB, pitch 1.3, and `window_rattle` 0 dB, both at `window_utility` with `Sfx.play` (noise 0; it is dormant and this is not a player action). Played by the audio director |
| `reading` | beds continue at -6 dB (duck D6); the world's one-shots and emitters pause with the tree; paper sounds on `UI` |
| `paused` | everything paused except `UI` |
| Cue `front_door_opened` | `Rain` filter 1800 -> 7000 Hz and `Rain` bus +6 dB over 1.0 s |
| `escaped` (t = 0) | world voices and tension fade out over 0.5 s; `Rain` filter -> 20500 Hz, `amb_rain` layer -> 0 dB over 0.5 s (rain full and open); 4.0 s of rain alone; then `escape_door_creak`; rain continues until the player leaves the screen |
| `dead` | 7.3 |

`rain_states` rows (tech 4.6 format): `reset` -> 1800 Hz, 0 dB, 0 s; `cue:front_door_opened` -> 7000 Hz,
+6 dB, 1.0 s; `state:escaped` -> 20500 Hz, +6 dB, 0.5 s. `escape_layers` = `{amb_rain: 0.0}`.

---

## 10. Tension layer (drones and textures only - never music) and silence

Two looping sound-effect drones and two one-shot textures, all 2D on `Tension`. No pitch material, no
rhythm beyond a slow throb, no instruments.

| Layer | Group | What it is |
|---|---|---|
| L1 | `tension_low` | low unpitched drone with a slow pulsing throb - "it is looking" |
| L2 | `tension_high` | harsh grinding metallic drone - "it has you" |
| T1 | `sting_spotted` | one violent scraped-metal stab the instant a chase starts (with its shriek) |
| T2 | `tension_swell` (P2) | one slow rising scrape: at cue `s6_started`, and when a search begins in the room where the player is hiding; cooldown 20 s |

Target level of each loop by stalker state (dB on the layer; "off" = faded out and stopped). These are
the values of tech 4.9's `layer_targets`:

| Stalker state (`layer_targets` key) | L1 `tension_low` | L2 `tension_high` |
|---|---|---|
| `dormant`, `breakout`, `patrol` (including `listen` and the answer), `retreat` | off | off |
| `investigate` | -16 | off |
| `search` | -12 | off |
| `inspect` of the **player's own** spot (`inspect_own`) | off (out over 0.6 s) | off |
| `inspect` of another spot (`inspect_other`) | -12 | off |
| `chase` | -14 (kept underneath) | -5 |
| `attack` | -14 | -3 |
| `stagger` | off | off |

L1 also gains +0 dB when it is 12 m or farther, rising linearly to +4 dB at 3 m (`layer1_trim_db` 4.0,
`trim_near_m` 3.0, `trim_far_m` 12.0).

| Change (`fade_s` key) | Fade |
|---|---|
| level 0 -> 1 (`up_0_1`) | L1 in over 2.0 s |
| level 1 -> 2 (`up_1_2`) | L2 in over 0.25 s; L1 to -14 dB over 0.25 s |
| level 2 -> 1, trail lost (`down_2_1`) | L2 out over 2.5 s; L1 to its target over 2.5 s |
| level 1 -> 0, it gives up (`down_1_0`) | L1 out over 5.0 s - its footsteps recede into nothing |
| any -> `stagger` (`stagger`) | both out in 0.4 s: the shot kills the dread dead |
| `inspect` of the player's spot begins / ends without a find (`inspect_own_in` / `inspect_own_out`) | out over 0.6 s / L1 back to -12 dB over 1.5 s |
| cue `s6_stair_pause` (`s6_pause`, `s6_pause_hold_s` 3.0) | both out in 0.5 s for 3.0 s |
| death | cut at 0.9 s with everything else |

Nothing non-diegetic plays while it is unaware, however close it is: then there are only its feet, its
throat, the flashlight buzz and the player's own breath and heart.

**Where silence is used on purpose**

| # | Moment | What is removed |
|---|---|---|
| 1 | S2, 0.0-2.5 s after the smash | all ambience (-50 dB), all emitters, idle bulb ticks, tension, settling, thunder |
| 2 | It inspects the player's hiding spot | tension; while breath is held also the player's breathing and 6 dB of ambience. What is left: heartbeat, its breath at the slats, its palm on the door |
| 3 | S4, 25 s after the first search | settling, thunder, tension: the deepest relief in the level |
| 4 | `study` | rain, emitters, nearly all reverb |
| 5 | `child_bedroom` | beds at -30 / -34 dB, no emitters |
| 6 | S6, 3 s at the top of the stairs | every stalker sound and the tension layer |
| 7 | `cellar` | rain, wind, thunder, settling: only furnace, drip and what comes through the ceiling |
| 8 | After each gunshot | 12 dB of ambience and 6 dB of the player's own steps for 2.5 s, under the ear ring |
| 9 | Death, 0.9-2.9 s | everything, UI included |
| 10 | Escape, first 4 s | everything but open rain |
| 11 | Calm exploration | the player does not breathe audibly and no drone plays: the house is quiet enough to hear a tap drip two rooms away |
| 12 | The answer (S7), 3.0 s | its feet: one long inhale in a house that has stopped walking |
| 13 | 8 s after an S1 stir | house settling: the stir stands alone |

---

## 11. UI sounds

2D on `UI` (-6 dB), the only bus that plays while the tree is paused. Dry, small, wooden and papery -
nothing electronic. One clip, `ui_tap`, voices every button by level and pitch.

| Moment | Group | Level / pitch |
|---|---|---|
| Any menu button (Options, Resume, Restart, Quit to title, Title, toggles) | `ui_tap` | 0 dB, 1.0 |
| Begin, Try again, Play again | `ui_tap` | +3 dB, pitch 0.7 (the heavier knock; `sfx_confirm`) |
| PAUSE pressed (pause screen opens) | `ui_tap` | pitch 0.8 |
| Options slider, each 10 % step | `ui_tap` | -8 dB, pitch 1.3 |
| Note picked up (overlay opens) | `note_pickup` | EVENT 0.03 in the world |
| Note overlay closed | `ui_note_close` | - |
| Pickup refused (carry limit); flashlight held with no spare (6) | `ui_tap` | pitch 0.7 |
| Inventory: an item is added (battery count, key icons, ammo count) | the pickup's own world sound (4.6) | no extra HUD sound |
| Objective, thought and tutorial lines; hold ring; noise ring | none, on purpose | text must never mask the house |
| In-game touch buttons (crouch, sprint, flashlight...) | none | their world sound is the feedback |
| Title: the failing letter's flicker (level_art B6.4) | none, on purpose | the only bulb sound is on `Objects`, which belongs to the world; the title's sound is the foyer's rain and wind |

---

## 12. Mix

### 12.1 Relative levels

Reference: the player's walking footstep on wood (clip -13 dB) heard in the room. Everything is placed
around it with clip `volume_db` (files are peak-normalised, Appendix C); bus faders stay at the defaults of
section 1 unless the owner retunes. With the near-field rule of section 1 the right-hand column is what
reaches the ear for a source inside its unit distance (`max_distance` / 4: 3 m for a footstep, 7 m for a
slam, 10 m and more for the shot); farther away it falls off, and player sounds are never boosted when close.

| Family | Clip dB (with offsets) | Against the reference |
|---|---|---|
| Gunshot; cellar blows and burst; bank smash | +3; +3 / +5 / +4; +2 | +15 to +18 dB: the ceiling; they hit the limiter |
| Board comes free; its shriek, stagger scream | +1; +2 | +14 to +15 dB (its voice up to 6 dB more inside 5 m, never past +6 dB) |
| Door shoved; locker torn open | -1; 0 | +12 to +13 dB |
| Door slam, bulb burst, closet torn open | -3 | +10 dB |
| Door dragged, quick door | -4; -5 | +8 to +9 dB |
| Stalker footsteps | -8 to -3, bus +2, state -2 to +6 | +7 dB (patrol on carpet) to +18 dB (chase on stairs) at 7 m, up to 6 dB more inside 3.5 m; they must survive 15 m and a wall |
| Debris step, gasp, creaky tread | -7 | +6 dB |
| Pry start, rattles, quick drawers, locker, creaky board | -8 | +5 dB |
| Crowbar, reload, window, deadbolt, stairs step | -10 to -9 | +3 to +4 dB |
| Stalker vocals: snarl, click, hiss, inhale | -9 to -3 | +4 to +10 dB: above the player's feet, below a slam; up to 6 dB more when close |
| Player footsteps, walking | -18 (carpet) to -10 (stairs) | -5 to +3 dB; sprint +6 dB on top, crouch -10 dB |
| Unlock, closet, panting, slow door, dry fire, battery swap | -17 to -12 | +1 to -4 dB |
| Slow drawers, key, switch, under-bed slide, pickups, peek, casing, flashlight click, cloth, pistol draw | -21 to -17 | -4 to -8 dB: felt as much as heard |
| Player breath, heartbeat (2D) | -14, -8 (state offsets in 7) | close and dry, always intelligible while hiding |
| Emitter one-shots (drips, ticks, knocks) | -14 to -8 | -1 to +5 dB at the source (+3 dB with the ear against it), gone by 7-12 m |
| Room beds | -10 (rain at the utility window) to -34 | a floor, never a wash |
| Tension loops | -16 to -3 by state | under the diegetic sound except in a chase |
| UI | -12 to -1, bus -6 | modest |

### 12.2 Ducking rules

A duck is a temporary offset added to a bus volume by the audio director; offsets add up, the result is
clamped at -60 dB, fades are linear in dB. These are the rows of tech 4.6's `ducks` export
(`hold_s` -1 = held until `stop`, or while the condition is true).

| id | `start` | `stop` | Bus | `depth_db` | `attack_s` | `hold_s` | `release_s` | Why |
|---|---|---|---|---|---|---|---|---|
| D1 | `cue:s2_started` | `cue:s2_emerged` | `Ambience` | -50 | 0.3 | -1 | 4.0 | the S2 silence (every emitter also stops itself, 9.2) |
| D2a | `sound:pistol_shot` | - | `Ambience` | -12 | 0.05 | 0.4 | 2.5 | deafened by the shot |
| D2b | `sound:pistol_shot` | - | `Footsteps` | -6 | 0.05 | 0.4 | 2.5 | the player's own steps too |
| D3a | `sound:bank_smash` | - | `Ambience` | -8 | 0.05 | 0.5 | 1.5 | the smash rings |
| D3b | `sound:board_break_free` | - | `Ambience` | -8 | 0.05 | 0.5 | 1.5 | the board rings |
| D4 | `tension:2` | - | `Ambience` | -6 | 0.5 | -1 | 3.0 | `chase`, `attack` |
| D5 | `breath_hold` | - | `Ambience` | -6 | 0.3 | -1 | 0.8 | hiding and holding breath |
| D6 | `state:reading` | - | `Ambience` | -6 | 0.3 | -1 | 0.5 | reading a note |

Not ducks: the death cut (every voice stopped at 0.9 s, 2.0 s of silence, then the death drone only; 7.3)
and the `World` compressor (threshold -10 dB, 3:1, 5 ms / 200 ms), which by itself pushes the room down
briefly under a slam or a shot.

Never ducked: `StalkerFeet`, `StalkerVoice`, `StalkerClose`. The player must never lose it because of the mix.

### 12.3 `noise_loudness` by sound family (copied from brief 6.3 v1.1; the manifest carries exactly these)

| Brief 6.3 row | Group(s) | `noise_loudness` | Clip dB |
|---|---|---|---|
| Pistol shot | `pistol_shot` | 1.00 | +3 |
| `piggy_bank` smash | `bank_smash` | 1.00 | +2 |
| Board comes free | `board_break_free` | 0.90 | +1 |
| Door `quick` close (slam) | `door_slam` | 0.55 | -3 |
| `door_front` dragged open (each hold start) | `front_door_drag` | 0.50 | -4 |
| Door `quick` open | `door_creak_fast` | 0.45 | -5 |
| Footstep `debris` (walk) | `footstep_debris` | 0.36 | -7 |
| Gasp when breath runs out | `breath_gasp` | 0.35 | -7 |
| `creaky_tread` (walk; 0.10 crouch, 0.50 sprint) | `creak_tread` | 0.32 | -7 |
| `creaky_board` (walk; 0.08 crouch, 0.45 sprint) | `creak_board` | 0.30 | -8 |
| Board pry begins (once per board, first hold only) | `board_pry_start` | 0.30 | -8 |
| Locked door rattle (`door_study`, `door_cellar` padlock) | `door_locked_rattle`, `padlock_rattle` | 0.30 | -8 |
| `door_front` tried by hand | boards on: `board_pry_start` (pitch 0.8); boards off: `door_locked_rattle` | 0.30 | -8 |
| `back_door_utility` tried | `door_locked_rattle` (pitch 0.8) | 0.30 | -8 |
| Drawer / cabinet `quick` | `drawer_yank`, `drawer_shut`, `cabinet_snap` | 0.30 | -8 |
| Enter or exit `locker` | `locker_door` | 0.30 | -8 |
| Pick up `crowbar`; pistol reload | `pickup_crowbar`; `reload_mag_out` | 0.25 | -9; -10 |
| Footstep `stairs` | `footstep_stairs` | 0.22 | -10 |
| `window_utility` rattle; deadbolt turns; winded panting | `window_rattle`; `deadbolt_turn`; `pant_winded` | 0.20 | -10; -10; -12 |
| Footstep `tile` | `footstep_tile` | 0.18 | -12 |
| Footstep `wood` | `footstep_wood` | 0.16 | -13 |
| Unlock a door; enter or exit `closet` | `door_unlock`; `closet_door` | 0.15 | -12 |
| Footstep `concrete` | `footstep_concrete` | 0.14 | -14 |
| Door `slow`; pistol dry fire; battery swap | `door_creak_slow`; `pistol_dry`; `flashlight_cap` | 0.10 | -16; -17; -17 |
| Footstep `carpet` | `footstep_carpet` | 0.08 | -18 |
| Pick up a key; drawer / cabinet `slow`; shell casing | `pickup_key`; `drawer_slide`, `cabinet_open`; `casing_hard`, `casing_soft` | 0.06 | -17; -18; -20, -21 |
| `light_switch`; enter or exit `under_bed`; pistol draw / holster | `light_switch`; `under_bed_slide`; `pistol_draw` | 0.05 | -19; -19; -20 |
| Flashlight click, flashlight dying; peek | `flashlight_click`, `flashlight_die`; `peek_creak` (bed: `cloth_rustle` passed 0.04) | 0.04 | -20 |
| Pick up `battery`, `ammo`, `pistol`, `note` | `pickup_battery`, `pickup_ammo`, `pickup_pistol`, `note_pickup` | 0.03 | -20, -20, -19, -12 (2D) |
| Stance change | `cloth_rustle` | 0.02 | -20 |
| Turn on the spot while standing | `foot_scuff` | 0.02 | -20 |
| Stalker, house, ambience, tension, UI, every LAYER-only group | all other groups | 0 | - |

Footstep rows are the `walk` values; sprint is x 2.4 and crouch x 0.3 in code (3.1). A group used on two
rows passes its loudness explicitly where it differs from the manifest value (`cloth_rustle` 0.04 for the
under-bed peek; creaks by gait).

---

## 13. Clip count, credits, what to cut first

Estimate rule: automatic duration = 50 credits; set duration = 10 credits per second.

| Category | Clips | P0 | P1 | P2 | Loops | Auto-duration | Credits P0 | P1 | P2 | Total |
|---|---|---|---|---|---|---|---|---|---|---|
| `footsteps` | 24 | 15 | 9 | 0 | 0 | 0 | 92 | 58 | 0 | 150 |
| `stalker_steps` | 14 | 9 | 5 | 0 | 0 | 0 | 58 | 32 | 0 | 90 |
| `doors` | 21 | 16 | 5 | 0 | 0 | 6 | 414 | 115 | 0 | 529 |
| `objects` | 21 | 16 | 5 | 0 | 0 | 3 | 211 | 76 | 0 | 287 |
| `gun` | 10 | 5 | 4 | 1 | 0 | 2 | 74 | 67 | 30 | 171 |
| `flashlight` | 6 | 4 | 2 | 0 | 0 | 0 | 25 | 10 | 0 | 35 |
| `body` | 12 | 7 | 4 | 1 | 0 | 0 | 95 | 55 | 6 | 156 |
| `stalker` | 18 | 9 | 8 | 1 | 2 | 3 | 348 | 166 | 8 | 522 |
| `ambience` | 17 | 5 | 12 | 0 | 7 | 0 | 420 | 373 | 0 | 793 |
| `tension` | 5 | 3 | 1 | 1 | 3 | 0 | 350 | 20 | 40 | 410 |
| `ui` | 2 | 1 | 1 | 0 | 0 | 0 | 5 | 8 | 0 | 13 |
| **Total** | **150** | **90** | **56** | **4** | **12** | **14** | **2092** | **980** | **84** | **3156** |

- **150 clips** (the cap), 116 groups, **12 loops** (the cap) totalling 111 s (1,110 credits), none longer
  than 15 s. Steady textures were shortened in v1.1 (rain and chimney wind 10 s, room tones, window rain
  and death drone 8 s): a failed seam now costs 80-100 credits to re-roll, not 150.
- **P0 + P1 = 3,072 credits** (limit 4,500): 1,428 credits are left for re-rolls. Reserve about 150 for
  the nine player-voice clips (they must be one person, Appendix C) and about 300 for loop seams; spend
  the rest on P0 first. With P2: 3,156.
- 32 of the 150 clips are single footsteps (18 player, 14 stalker): three variations of every player
  surface and of the stalker's wood, carpet and concrete - the floor it walks most, the floor of the first
  hide and the floor of the cellar.
- Short set durations (0.5-1.0 s) on steps, clicks and ticks are what make this fit; the 14
  automatic-duration clips are the ones whose natural tail matters (shot, smash, slam, shriek, bursts).

**Cut order** (each step keeps the game complete; the fallback is what plays instead). Footstep variations
go last: the feet are what the player listens to all game.

| Order | Cut | Saves | Fallback |
|---|---|---|---|
| 1 | P2 (4 clips): `ear_ring`, `tension_swell`, `player_startle`, `stalker_joint` | 84 | nothing plays (the group is missing, `Sfx` skips it); duck D2 stays (for `ear_ring`: superseded by Appendix F, F4) |
| 2 | Thunder (`thunder_roll_01`) - the brief marks the thunder mask P1 | 40 | no thunder, no mask (tech 4.10) |
| 3 | P1 variations of sounds that keep a P0 clip, not footsteps (12 clips): `door_creak_slow_02`, `board_break_free_02`, `pistol_shot_02`, `pant_winded_02`, `breath_fear_02`, `breath_fear_03`, `stalker_stir_02`, `stalker_stir_03`, `stalker_click_02`, `stalker_inhale_02`, `stalker_shriek_02`, `house_settle_02` | 302 | `pitch_random` carries the variety |
| 4 | P1 texture (10 clips): `amb_wind_chimney`, `amb_rain_window`, `wind_boards`, `shutter_knock`, `pipes_knock`, `cellar_drip`, `tap_drip`, `metal_tick`, `house_settle_01`, `fridge_shudder` | 318 | rooms keep their bed only; raise `amb_rain` 4 dB in `utility_room` and `foyer` |
| 5 | P1 layers (20 clips): `door_latch`, `board_pry_strain`, `board_drop`, `key_drop`, `battery_slide`, `flashlight_stutter`, `reload_mag_in`, `reload_slide`, `casing_soft`, `breath_hold_in`, `bulb_flicker`, `pickup_ammo`, `pickup_pistol`, `wood_splinter`, `stalker_snarl`, `stalker_attack`, `stalker_retreat`, `sting_spotted`, `ui_note_close`, `foot_scuff` | 235 | the EVENT each one decorates still plays; the `fallback_groups` below cover the rest; no turn scuff sound (its 0.02 event is still emitted) |
| 6 | P1 footstep variations (13 clips): the `_03` clips of the six `footstep_*` groups, `creak_board_02`, `creak_tread_02`, `stalker_step_wood_03`, `stalker_step_tile_02`, `stalker_step_concrete_02`, `stalker_step_concrete_03`, `stalker_step_stairs_02` | 85 | the group's other clips |
| never | the 90 P0 clips (2,092 credits) | - | every row of brief 6.3, six surfaces for both walkers (three carpet steps for the stalker: the first hide), both stalker breath loops, breath pressure and release, the padlock, the hand drag, both tension loops, the death drone and the beds |

**`fallback_groups`** (tech 4.1 export; a group whose files are all missing -> what plays instead, one
level deep) (superseded by Appendix F, F4):

| Missing group | Plays instead | Level / pitch |
|---|---|---|
| `pickup_ammo`, `pickup_pistol` | `pickup_battery` | 0 dB |
| `casing_soft` | `casing_hard` | -6 dB |
| `stalker_attack`, `stalker_retreat` | `stalker_shriek` | 0 dB |
| `ui_note_close` | `note_pickup` | 0 dB |
| `wood_splinter` (a closet torn open, the second cellar blow, a door burst in a chase) | `door_shove` | -3 dB |
| `board_drop` | `drawer_shut` | pitch 0.7 |

The locker's tear-open needs no fallback (it is built from the P0 `locker_door`). `ui_confirm` no longer
exists as a group: Begin and the retry buttons use `ui_tap` directly (section 11), so tech's
`ui_confirm` fallback row is dropped.

---

## Appendix A - hook map (default value of every `sfx_*` / `sfxp_*` property)

Owner packages as in tech 4.12 and 10. Property names are suggestions except those tech.md already fixes.
Every manifest group appears here at least once; the two prefix hooks are written out in full. A hook
set to the same group as another is not a second owner: each row lists what that one component plays.

| Package / component | Hook = group |
|---|---|
| player / footsteps | `sfxp_footstep` = `footstep_` -> `footstep_carpet`, `footstep_concrete`, `footstep_wood`, `footstep_tile`, `footstep_stairs`, `footstep_debris`; `sfx_creak_board` = `creak_board`; `sfx_creak_tread` = `creak_tread`; `sfx_scuff` = `foot_scuff`; `sfx_cloth` = `cloth_rustle` |
| player / movement, breath | `sfx_pant` = `pant_winded`; `sfx_breath` = `breath_fear`; `sfx_hold_in` = `breath_hold_in`; `sfx_release` = `breath_release`; `sfx_gasp` = `breath_gasp`; `sfx_pressure` = `breath_pressure`; `sfx_startle` = `player_startle` |
| player / flashlight | `sfx_click` = `flashlight_click`; `sfx_die` = `flashlight_die`; `sfx_stutter` = `flashlight_stutter`; `sfx_buzz` = `flashlight_buzz`; `sfx_cap` = `flashlight_cap`; `sfx_battery` = `battery_slide`; `sfx_refused` = `ui_tap` |
| gun | `sfx_shot` = `pistol_shot`; `sfx_ear_ring` = `ear_ring`; `sfx_dry` = `pistol_dry`; `sfx_reload_out` = `reload_mag_out`; `sfx_reload_in` = `reload_mag_in`; `sfx_reload_slide` = `reload_slide`; `sfx_casing_hard` = `casing_hard`; `sfx_casing_soft` = `casing_soft`; `sfx_draw` = `pistol_draw` (there is no tail hook) |
| interactables / door | `sfx_open_slow` = `door_creak_slow`; `sfx_close_slow` = `door_creak_slow`; `sfx_open_quick` = `door_creak_fast`; `sfx_close_quick` = `door_slam`; `sfx_latch` = `door_latch`; `sfx_stop` = `door_latch`; `sfx_swing_fast` = `door_creak_fast`; `sfx_locked` = `door_locked_rattle`; `sfx_unlock` = `door_unlock`; `sfx_shoved` = `door_shove`; `sfx_splinter` = `wood_splinter` |
| interactables / cellar door (the single owner of the S2 blows, splinter, burst and skitter) | `sfx_locked` = `padlock_rattle`; `sfx_blow` = `cellar_blow`; `sfx_splinter` = `wood_splinter`; `sfx_burst` = `cellar_door_burst`; `sfx_padlock_skitter` = `padlock_skitter` |
| interactables / front door | `sfx_locked` = `door_locked_rattle` (boards off, no key); `sfx_boards_tried` = `board_pry_start` (boards on, no crowbar); `sfx_pry_start` = `board_pry_start`; `sfx_pry_strain` = `board_pry_strain`; `sfx_pry_slip` = `board_pry_start`; `sfx_board_free` = `board_break_free`; `sfx_board_drop` = `board_drop`; `sfx_deadbolt` = `deadbolt_turn`; `sfx_deadbolt_back` = `door_latch`; `sfx_drag` = `front_door_drag`; `sfx_drag_back` = `drawer_shut` |
| interactables / drawer | `sfx_open_slow` = `sfx_close_slow` = `drawer_slide`; `sfx_open_quick` = `drawer_yank`; `sfx_close_quick` = `drawer_shut`; `sfx_stop` = `drawer_shut` |
| interactables / cabinet | `sfx_open_slow` = `sfx_close_slow` = `cabinet_open`; `sfx_open_quick` = `sfx_close_quick` = `cabinet_snap`; `sfx_stop` empty |
| interactables / light | `sfx_switch` = `light_switch`; `sfx_flicker` = `bulb_flicker`; `sfx_burst` = `bulb_burst` |
| interactables / pickup | `sfx_pickup` = `pickup_battery` / `pickup_ammo` / `pickup_pistol` / `pickup_key` / `pickup_crowbar` per scene; note: `sfx_pickup` = `note_pickup`; `sfx_refused` = `ui_tap` |
| interactables / breakable | `sfx_windup` = `cloth_rustle`; `sfx_smash` = `bank_smash`; `sfx_drop` = `key_drop` |
| interactables / hiding spot | closet: `sfx_door` = `closet_door`, `sfx_peek` = `peek_creak`, `sfx_tear` = `wood_splinter`; locker: `sfx_door` = `locker_door`, `sfx_peek` = `peek_creak`, `sfx_tear` = `locker_door`, `sfx_tear_layer` = `door_shove`; under_bed: `sfx_door` = `under_bed_slide`, `sfx_peek` = `cloth_rustle`, `sfx_tear` empty; all: `sfx_cloth` = `cloth_rustle`, `tear_delay_s` = 0.40 |
| interactables / inspect | `window_utility`: `sfx_inspect` = `window_rattle`; `back_door_utility`: `sfx_inspect` = `door_locked_rattle` |
| stalker / audio | `sfxp_footstep` = `stalker_step_` -> `stalker_step_wood`, `stalker_step_tile`, `stalker_step_carpet`, `stalker_step_concrete`, `stalker_step_stairs`, `stalker_step_debris`; `sfx_creak_board` = `creak_board`; `sfx_creak_tread` = `creak_tread`; `sfx_breath_move` = `stalker_breath_rattle`; `sfx_breath_close` = `stalker_breath_close`; `sfx_stir` = `stalker_stir`; `sfx_hasp` = `padlock_rattle`; `sfx_click` = `stalker_click`; `sfx_inhale` = `stalker_inhale`; `sfx_hiss` = `stalker_hiss`; `sfx_hand_drag` = `stalker_hand_drag`; `sfx_joint` = `stalker_joint`; `sfx_shriek` = `stalker_shriek`; `sfx_snarl` = `stalker_snarl`; `sfx_attack` = `stalker_attack`; `sfx_stagger` = `stalker_stagger`; `sfx_retreat` = `stalker_retreat`; `sfx_death_crack` = `death_crack`; `sfx_palm_closet` = `closet_door`; `sfx_palm_locker` = `locker_door`; `sfx_nest_paw` = `cloth_rustle`. No `sfx_blow`, no `sfx_burst`: those are the cellar door's |
| audio_runtime / director | `tension_groups` = `tension_low`, `tension_high`; `sfx_sting` = `sting_spotted`; `sfx_swell` = `tension_swell`; `sfx_death_drone` = `death_drone`; `sfx_heartbeat` = `heartbeat`; `sfx_settle` = `house_settle`; `sfx_thunder` = `thunder_roll`; `sfx_escape_creak` = `escape_door_creak`; `sfx_sash_drop` = `door_slam`; `sfx_sash_rattle` = `window_rattle`; room layers `amb_rain`, `amb_roomtone_house`, `amb_roomtone_cellar` |
| level / emitters (`sfx_group`) | `amb_rain_window`, `amb_fridge_hum`, `amb_wind_chimney`, `amb_furnace_hiss`, `fridge_shudder`, `tap_drip`, `metal_tick`, `pipes_knock`, `shutter_knock`, `cellar_drip`, `wind_boards`, `house_settle` (9.2) |
| ui | `sfx_tap` = `ui_tap`; `sfx_confirm` = `ui_tap` (played at +3 dB, pitch 0.7); `sfx_note_close` = `ui_note_close` |

---

## Appendix B - what this file asks of the other documents

**Status at plan lock:** every ask below was accepted. B2 is written into tech.md (see its section 13),
B3 is ruled on in brief.md section 13, B4 is in level_art.md C1. The list is kept as the record of why.

**B1. Mechanisms tech.md already provides (v1.1); this file only supplies the values.** Twin-bus
occlusion with slope and resonance; ducks, rain states and the hidden cut-off per spot kind as data; the
emitters stopping and resuming on the S2 cues; the tension table, distance trim and stingers; the
heartbeat on `Body`; breathing and the flashlight buzz as retriggered one-shots; creaks forced on the
first foot in a zone; `stairs_stride_m`; `note_pickup` played with `play_noise` before `Game.open_note`;
a `burst` light's switch still clicking; the end-state gate; the fallback table.

**B2. New asks to the Technical Director (each is small; none changes an `Sfx` signature).**

1. Per-voice `max_db` (section 1): `max(v, min(v + near_boost_db[bus], near_ceiling_db))` instead of the
   fixed 3.0 of tech 4.3. Two exports on the backend: `near_boost_db` (Dictionary) and `near_ceiling_db`.
2. Stalker `strides` (tech 5.7) take the keys and values of 3.2: `patrol` 0.9, `search` 0.9, `investigate`
   1.0, `investigate_alert` 1.15, `chase` 1.0 (also used when it investigates at chase speed), `retreat`
   1.2; `stairs_stride_m` 0.45 unchanged. Tech's printed defaults (0.9 / 1.4) are v1's.
3. Player footsteps (tech 5.1): stair strides 0.667 / 1.0 / 0.333 m on surface `stairs`; the stop step;
   the bump rule (3.1).
4. Run start and return to title (9.5): `World` and `Body` voices fade over 0.3 s instead of stopping "at
   once" on `Level.level_cleared` (tech 4.3); the director plays the sash drop 0.3 s after `run_started`.
5. `SfxEmitter3D`: a 16th node, `emit_foyer_porch_rain`; and one more optional export, `end_on_cue`
   (stop for good), set to `front_door_opened` on `emit_foyer_door_wind` only (9.2). Without it the gusts
   simply continue for the last seconds of the game.
6. Front door (tech 5.6): the hand-try with the boards on plays `sfx_boards_tried` (`board_pry_start`,
   pitch 0.8) instead of `sfx_locked`; release layers for pry, deadbolt and drag (4.3).
7. Hiding spot (tech 5.6): `tear_open()` starts the tear sound `tear_delay_s` (0.40 s) after
   `tear_started`, not at it; the locker has a second layer; under a bed the spot plays nothing (4.7, 7.3).
8. Door and drawer end stops (`sfx_stop`, 4.1, 4.4); the bathroom tube ticking on its dropouts and at
   switch-on; the kitchen bulb ticking on its S1 dip; idle bulb ticks held during S2 (4.5).
9. Flashlight (tech 5.3): refusal tap at 0.5 s of a hold with no spare; one stutter when the charge
   crosses 20 %; the swap's last click only if `wanted_on` (6).
10. Breath (tech 5.4): stop the previous `breath_fear` voice before each retrigger; pitches 1.15 and 1.35;
    `breath_gasp` as a layer on `torn_open`; `player_startle` no longer fires on a bursting bulb (7).
11. Stalker audio (tech 5.7): the palm on the door during `inspect`, the nest pawing, the hand slap while
    fleeing, breath and whimper while cowering, snarl / attack timing of a hidden kill (8.1, 7.3); the
    answer's inhale at +6 dB, pitch 0.9.
12. Settling (tech 4.8): one more condition, `settle_quiet_after_stir_s` = 8 (9.3).
13. UI: `sfx_confirm` = `ui_tap` at +3 dB, pitch 0.7; drop `ui_confirm` from `fallback_groups`; add the
    `wood_splinter` and `board_drop` rows (13).
14. Level of the listener (tech 3.5, 4.5): `get_acoustic` is called with the camera position and
    `floor_at` splits at y -1.3. The cellar floor is y -2.6 and the standing eye height 1.6, so a standing
    player in the cellar has a camera at y -1.0 and is classed as ground floor (a crouched one is not):
    the kitchen would sound `OPEN_PATH` standing and `OTHER_FLOOR` crouched. Use the player's feet for
    the listener's level, or put the split inside the slab (between y -0.4 and 0.0). The sources this
    file places by height (dormant breath y 0.1, S1 stir y -1.6) are right either way.

**B3. For the Game Director (numbers are the brief's; these change how often a row fires, or add nothing).**

1. Stairs: the player now makes 6 / 12 / 4 footstep events per flight (walk / crouch_walk / sprint)
   instead of 4 / 6 / 3, each with the unchanged `stairs` loudness. Brief 5.1's "distance per footstep"
   therefore does not hold on the stair ramp.
2. Stopping a walk or crouch_walk past half a stride lands the trailing foot: one extra ordinary footstep
   event per stop.
3. Sprinting into a wall lands the pending step early as one ordinary `sprint` step. Walking into a wall
   is a LAYER (cloth and scuff) with no noise event, because brief 6.3 has no row for it; if it should be
   heard by the stalker, give it a row (0.02 would match its level).
4. The player's voice: all nine breath clips are prompted as "adult man". To change the character,
   replace those two words in the nine prompts (one constant) before generation.
5. The run opens with the sash dropping shut behind the player (noise 0).

**B4. For the Level / Art Director.** Part C needs a 16th row: `emit_foyer_porch_rain` at the reserved
place `anchor_porch_rain` (7.95, 8.0, 2.4). Everything else in 9.2 is looked up in C1 by node name.

---

## Appendix C - delivery spec for the sound pipeline

Everything here can be done by a script with `ffmpeg` (with libvorbis) and NumPy. No SciPy, no soundfile,
and no step that needs ears; what only ears can judge is listed at the end for the owner.

**Generation.** Model `eleven_text_to_sound_v3` only, with the manifest's `prompt`, `duration_seconds`
(omit when null), `prompt_influence` and `loop`. **Never a music model.** Ask for uncompressed output
(`pcm_44100`) where the plan offers it; otherwise take the highest-bitrate MP3 offered. Generate the nine
player-voice clips in one batch, one after another.

**Decode.** `ffmpeg -i <in> -f f32le -ac 1 -ar 44100 -` into `numpy.frombuffer(..., dtype=float32)` (2D
loops may be kept stereo: `-ac 2`). MP3 adds encoder delay and padding at both ends, so every decoded
file is trimmed of leading and trailing silence below -50 dBFS before anything else
(superseded by Appendix E, E1.5). Output is written by
piping the array back to ffmpeg (`-f f32le -ar 44100 -ac N -i -`).

**One-shots** -> mono, 44.1 kHz, 16-bit WAV (`-c:a pcm_s16le`):

1. Leading silence: at most 2 ms before the first sample above -50 dBFS (a footstep must start on its
   transient). (superseded by Appendix E, E1.6)
2. Onset count. Envelope = RMS in 5 ms windows, hop 2.5 ms, in dB relative to the clip's peak. An onset is
   the envelope rising above -30 dB after at least 60 ms below -40 dB (the first sound counts as one).
   The single-hit clips must have exactly one onset: every `footstep_*` and `stalker_step_*`,
   `light_switch`, `flashlight_click`, `pistol_dry`, `pistol_shot`, `tap_drip`, `cellar_drip`,
   `metal_tick`, `death_crack`, `door_slam`, `door_shove`, `cellar_blow`, `key_drop`, `casing_soft`,
   `ui_tap`. If a second onset is found, cut the clip 10 ms before it with a 10 ms fade-out; if less than
   0.15 s is left, re-roll. Expected counts for the rest: `heartbeat` 1-2, `shutter_knock` 2-4,
   `pipes_knock` 2-4, `door_locked_rattle` 2-3; outside the range, re-roll.
   (superseded by Appendix E, E1.4)
3. Tail: cut where the envelope stays below -60 dB, with a 20 ms fade-out.
4. `highpass=f=30`, then peak-normalise to -3 dBFS.

**Loops** -> OGG Vorbis (`-c:a libvorbis -q:a 5`), 44.1 kHz; mono when `spatial` is `3d`, stereo allowed
when `2d`:

1. Trim silence at both ends (-50 dBFS). The model's loop flag cannot be trusted after an MP3 round trip.
2. Tail-over-head crossfade: take the last 80 ms, mix it with an equal-power curve over the first 80 ms,
   and drop those last 80 ms. The file is 80 ms shorter and its end now flows into its start.
3. Numeric seam check on the samples `s[0..N-1]` scaled to +/-1 after normalising (each channel): sample
   step `|s[0] - s[N-1]|` <= 0.02; slope step `|(s[1] - s[0]) - (s[N-1] - s[N-2])|` <= 0.02; RMS of the
   first 50 ms and of the last 50 ms within 3 dB of each other. If it fails, repeat step 2 with 100 ms;
   if it still fails, re-roll. (superseded by Appendix E, E1.2)
4. Normalise to -20 dBFS RMS with peaks under -6 dBFS; encode; decode the OGG again and run check 3 on
   the decoded samples. No fade-in or fade-out on a loop.

**Path** = the manifest's `file`. A clip that fails generation or its checks after two re-rolls is left
out: `Sfx` tolerates missing files, the fallbacks of section 13 apply, and the audit (tech 4.13) lists it.

**Numeric re-roll checks** (spectral centroid = magnitude-weighted mean frequency of the whole clip,
NumPy FFT):

- Single-hit clips have one onset; drips are single drops (step 2 above).
- No ambience one-shot is a single low thud: `house_settle`, `shutter_knock`, `pipes_knock`,
  `fridge_shudder` must have 2 or more onsets, or a spectral centroid above 250 Hz in their loudest 100 ms.
- Stalker steps are heavier than player steps: the centroid of each `stalker_step_<surface>` clip is
  below the median centroid of the `footstep_<surface>` clips. (superseded by Appendix E, E1.1)
- The two flashlight warnings differ: `flashlight_buzz` stays above -20 dB (re peak) for 200 ms or more;
  `flashlight_stutter` for less than 80 ms.
- The player is one person: the centroids of the nine player-voice clips lie between 0.7 and 1.4 times
  their median; re-roll the outliers (about 150 credits are reserved for this).
- Drones are not notes: in `tension_low`, `tension_high`, `death_drone` no spectral peak above 150 Hz
  stands more than 20 dB over the median of the spectrum; if a drone comes back tonal or rhythmic like a
  song, re-roll it. (superseded by Appendix E, E1.3)
- Variations differ: two clips of one group whose waveforms correlate above 0.9 after alignment count as
  one; re-roll the second.

**For the owner's ears (on the phone, in Xogot; nothing here blocks the build).** No clip contains a word
or a recognisable voice other than the player's breath; the nine breath clips sound like one person; the
stalker's steps read as bare, wet and heavy; the three debris steps sound like the same rubble; no
ambience sound could be taken for a footstep; the answer's inhale is heard in the foyer closet with the
stalker in the kitchen; the dormant breathing is found only with an ear near the cellar door.

---

## Appendix D - changes after review (v1 -> v1.1)

1. **Brief v1.1.** `board_pry_start` is 0.30, once per board, never on resume (4.3, 12.3, manifest);
   the three former "calls" are now brief rows (ground rule 2, 12.3); the answer's long inhale (8.1); the
   S2 first target note (8.3); a player sound without a row is a LAYER.
2. **One owner per sound** (ground rule 6, 4.2, 8.3 "Played by", Appendix A). The cellar door is the
   single owner of the S2 blows, splinter, burst and skitter, as tech 4.12 v1.1 fixed it; the stalker
   owns the stir, the hasp rattle and the inhale. The "whichever" note is gone.
3. **Near-field rule** (section 1): per-voice `max_db`; cloth layers lowered (-4 / +3 dB); 12.1 recomputed.
4. **Footsteps.** Player stair strides, stop step, bump rule, creaks on the first foot in the zone (3.1).
   Stalker stride table rebuilt so tempo rises with danger; hand slap while fleeing (3.2). Seven
   footstep clips added (three per player surface; stalker carpet 3, concrete 3); one mixed debris material.
5. **Acoustics** (2.3, 3.2, 8.1, 8.2): the stairwell rule is stated as the API gives it; the dormant
   breath is `BLOCKED`, the stir `OTHER_FLOOR`, both positioned from `stair_top_point`.
6. **Stalker voice range.** `stalker_inhale` 40 m (+10 dB at `s2_emerged`), `stalker_breath_rattle` 22 m,
   both re-trimmed. New body sounds by reuse: palm on the door, nest pawing, cowering, fleeing (8.1).
7. **Stops and ends.** Door, drawer, pry, deadbolt and drag end sounds (4.1, 4.3, 4.4); flashlight
   refusal, 20 % stutter, conditional last click, buzz on its own timer (6); bathroom tube, S1 dip, bulb
   ticks held in S2 (4.5); reload on the visible slide snap (5).
8. **Player body.** One speaker in nine prompts; no overlapping breaths (7.1); startle only where it
   cannot mislead (7.3); a timeline for death in a hiding spot on tech's `TEAR_OPEN_S` (7.3, 4.7).
9. **Ambience.** Emitter positions are level_art C1's; 16th emitter for the porch roof; door wind ends
   when the door opens (9.2); no thuds in the ambience, 8 s of quiet after a stir (9.3); run start and
   transition rules (9.5); thunder stays play-only (9.4).
10. **Manifest.** Cut: `ui_confirm_01`, `stalker_click_03`, `metal_tick_02`, `house_settle_03`,
    `hide_tear_metal_01`, `pistol_shot_tail_01`, `thunder_roll_02`. Added: `footstep_carpet_03`,
    `footstep_concrete_03`, `footstep_stairs_03`, `footstep_debris_03`, `stalker_step_carpet_02`,
    `stalker_step_carpet_03`, `stalker_step_concrete_03`. Priorities: `fridge_shudder`, `board_drop` to P1;
    `breath_pressure`, `breath_release`, `padlock_skitter`, `stalker_hand_drag` to P0. Prompts rewritten
    where they asked for several events, used visual or mood words, negatives or "bowed". Six loops
    shortened. Still 150 clips; P0 + P1 3,072 credits (was 3,331).
11. **Pipeline** (Appendix C): PCM or decoded MP3, numeric seam check, onset counting, ffmpeg + NumPy only.
12. **Kept against a suggestion.** `death_drone` stays its own clip (shortened to 8 s and reworded): it
    is the only sound of the death screen and plays on `Tension`, which no duck touches. `cabinet_open`
    stays: the suggested `peek_creak` carries a 0.04 loudness and the cabinet row is 0.06.

---

## Appendix E - rulings after the first generation pass

135 of 150 clips are delivered. This appendix rules on the fifteen that were left out, on the delivered
clips a measurement shows to be cut short, late or not the sound the game needs, and on the tool's four
departures from Appendix C. The figures quoted as evidence are ffmpeg measurements of the raw downloads
and of the delivered files ("est."); **the tool's own measurement decides every acceptance**. Nothing here
needs ears: each instruction is a fixed treatment with a measured acceptance.

Order of work: 1. implement E1; 2. re-process and re-check the delivered clips (E4); 3. deliver from
existing attempts (E2, kinds a and b; no credits); 4. generate (kind c), P0 before P1 before P2;
5. run the group checks over everything. **Replacement rule for the whole pass:** a new or re-processed
file replaces a game file only if it passes every check that applies to it; until then the current game
file stays and the clip is reported (E5.4). (superseded by Appendix F, F1.2) Where a kind-c ruling names a prompt, the coder first writes it
into that clip's `prompt` in the manifest, character for character; `duration_seconds`, `prompt_influence`
and `loop` stay as they are for every clip in this appendix.

### E1. Amended rules

Shared definitions. *Envelope* = Appendix C step 2: RMS in 5 ms windows, hop 2.5 ms, in dB relative to the
clip's peak. *Onset* = Appendix C step 2 (unchanged). `X(f)` = FFT of the whole delivered file (mono,
44.1 kHz); `E(a-b)` = sum of `abs(X(f))^2` over the bins with a <= f <= b.

**E1.1 Stalker step weight** (replaces "Stalker steps are heavier than player steps ..."). Measured on the
delivered WAV of each `stalker_step_<surface>` clip; both parts must hold:

- (i) *Thump centroid* `C_T = sum(f * abs(X(f))^2) / sum(abs(X(f))^2)` over 30 Hz <= f <= 1100 Hz. `C_T`
  of the stalker clip is below the median `C_T` of the delivered `footstep_<surface>` clips.
- (ii) *Floor survival* `FP = 20 * log10(max(abs(y)) / max(abs(x)))`, where `x` is the clip and `y` is the
  clip multiplied in the FFT domain by `H(f) = 1 / (1 + (f / 420)^4)` (zero phase; the floor twin of 2.3).
  `FP >= -6.0 dB`. For `stalker_step_debris` only: `FP >=` (median `FP` of `footstep_debris`) `+ 10 dB`.

Why the old rule misjudges: its centroid is magnitude-weighted over every bin up to 22 kHz, so some 20,000
bins of hiss and the claw tick this spec asks for outweigh the thump (the three `stalker_step_carpet_03`
attempts hold 87-95 % of their energy below 250 Hz and still read 2.5-3.0 kHz). What it still catches: a
thin slap or scrape with no body (est. `C_T` 320-775 Hz and `FP` -10 to -27 dB for the tile and concrete
attempts) and a step that vanishes through a floor. The band stops at 1100 Hz because that is what a wall
lets through (`BLOCKED`); 420 Hz is what a floor lets through (`OTHER_FLOOR`). Re-check: E4.3.

**E1.2 Loop seam** (replaces the two 0.02 limits of loop step 3). Per channel, samples scaled as the tool
scales them today (divided by the file's sample peak). `K` = the last 2205 and the first 2205 samples,
differences taken inside each block, never across the seam. `d1[n] = abs(s[n+1] - s[n])`,
`d2[n] = abs((s[n+2] - s[n+1]) - (s[n] - s[n-1]))`.

- sample step `abs(s[0] - s[N-1]) <= max(0.02, 95th percentile of d1 over K)`;
- slope step `abs((s[1] - s[0]) - (s[N-1] - s[N-2])) <= max(0.02, 95th percentile of d2 over K)`;
- RMS of the first 50 ms and of the last 50 ms within 3.0 dB of each other (unchanged);
- crossfade lengths are tried in the order 80, 100, 120, 160 ms and the first that passes is used; the same
  check must pass again on the samples decoded from the OGG; if no length passes, the attempt fails.

The ledger keeps storing the step, the slope, both percentiles and the crossfade length used. Why the old
rule misjudges: in rain, grinding metal and a throat rattle the loop's own median sample step is 0.036 to
0.070 of peak, so a fixed 0.02 measures the texture, not a click; no crossfade of such a signal can pass.
What it still catches: any step in a smooth loop (the limit is still 0.02 there), a step larger than the
signal itself makes 19 times in 20 right at the seam, and a level jump. All nine delivered loops passed the
stricter rule and therefore pass this one: none is re-checked.

**E1.3 Drone tonality** (replaces the statistic of "Drones are not notes"; the 20 dB limit stays). On the
loop decoded from its OGG: average the magnitude spectra of 8192-point Hann frames, 50 % overlap. Encoder
cut = the highest bin within 40 dB of the median of the whole spectrum; `f_top = min(16 kHz, encoder cut
/ 2^(1/6))`. For every bin from 150 Hz to `f_top`: its level over the median of the bins within +/- 1/6
octave of it is at most 20.0 dB. Why the old rule misjudges: the median of the whole spectrum includes the
band the Vorbis encoder removed and the near-empty top octaves of a low drone, so it measures spectral tilt
and every low drone fails, tonal or not. What it still catches: a note, which is far narrower than a third
of an octave and stands out of its own neighbourhood; a broad rough resonance does not. Re-check: E4.4.

**E1.4 Attack count** (replaces the onset count for the clips with an expected count: `heartbeat` 1-2,
`shutter_knock` 2-4, `pipes_knock` 2-4, `door_locked_rattle` 2-3; the ranges stay). With the envelope
`e[k]` (frames before the start of the file count as -120 dB), an *attack* starts at frame `k` when
(i) `e[k] >= -18 dB`, (ii) `e[k] - min(e[k-16 .. k-1]) >= 10 dB` (a rise of 10 dB within 40 ms) and
(iii) no attack started in the 120 ms before it (48 frames; closer rises belong to the same hit). The count
is the number of attacks; outside the range, the attempt fails. Why the old rule misjudges: it needs 60 ms
below -40 dB between hits, and neither a ringing pipe nor a knob held in a hand falls 40 dB in the 0.2-0.3 s
between two hits, so a true double rattle is counted as one. What it still catches: a single clack, a
continuous scrape with no new attack, and too many hits. Single-hit clips keep step 2 as written; E1.4 is
used on them only where a ruling below says so. Re-check: E4.5.

**E1.5 Trim follows the clip's own level** (replaces the fixed -50 dBFS of the decode trim for one-shots;
loops keep -50 dBFS). `P` = sample peak in dBFS of the decoded mono raw. Trim threshold
`= min(-50 dBFS, P - 30 dB)`, at both ends, same procedure as today. Every one-shot ends in a 20 ms
raised-cosine fade-out, whether or not step 3 cut it, and the at most 2 ms of lead kept by step 1 are
faded in. Why the old rule misjudges: raw peaks run from -1.3 to -38.6 dBFS, so a fixed -50 dBFS cuts a
quiet generation 11 to 30 dB under its own peak, in the middle of its decay (`pickup_ammo_01` was cut at
-16 dB, `peek_creak_01` at -17 dB at both ends), and the cut is then normalised up to full level. What it
still catches: encoder padding and silence, exactly as before for every raw louder than -20 dBFS.
Re-process: E4.1.

**E1.6 Cue clips start on their sound** (replaces one-shot step 1). For the cue groups listed here the file
starts 10 ms before the clip's first onset, measured on the trimmed raw, with a 5 ms raised-cosine fade-in
(superseded by Appendix F, F1.1);
everything earlier is discarded (by the definition of an onset it lies at least 30 dB under the clip's
peak). Acceptance: the first onset of the delivered file is at 0.015 s or earlier. All other one-shots keep
step 1 as written, with the E1.5 threshold. Cue groups: every single-hit group of step 2, and `bank_smash`,
`wood_splinter`, `board_break_free`, `board_drop`, `cellar_door_burst`, `padlock_skitter`, `padlock_rattle`,
`door_locked_rattle`, `window_rattle`, `shutter_knock`, `pipes_knock`, `cabinet_snap`, `drawer_yank`,
`drawer_shut`, `closet_door`, `locker_door`, `sting_spotted`, `stalker_stir`, `stalker_snarl`,
`stalker_attack`, `stalker_shriek`, `heartbeat`, `flashlight_cap`, `battery_slide`, `flashlight_stutter`,
`casing_hard`, `bulb_burst`, `pickup_pistol`, `pickup_key`, `pickup_ammo`, `pickup_battery`. Why the old
rule misjudges: it keys on the first sample above -50 dBFS, and a loud raw carries room noise above that
level long before the hit: `door_slam_01` sounds 0.68 s after its cue (the slam belongs at t 0.30 of a
0.35 s close), `bank_smash_01` 0.57 s (after its own `key_drop` at +0.45 s), `stalker_stir_01` 0.91 s (after
the padlock that answers it at +0.35 s), `door_shove_01` 0.28 s, `footstep_debris_02` 0.13 s. What it still
catches: any lead-in before the sound, now measured against the clip instead of full scale. Re-process: E4.2.

### E2. The fifteen

Kinds: a = amended check, b = existing attempt with a fixed treatment (no credits), c = new prompt.
"Normal steps" = the one-shot or loop steps of Appendix C with E1.

| Clip | Kind | Exact instruction | Acceptance (tool's measurement) | Attempts allowed | If it still fails |
|---|---|---|---|---|---|
| `stalker_step_wood_01` | a + b | Deliver attempt 2 `gYwrNJQAWskgGWFsRhgX`, normal steps, no treatment | E1.1 (est. `C_T` 101 Hz against a player median of 159 Hz; `FP` -1.2 dB); one onset | 0 new | c with prompt P10, 3 attempts (2.33 each); then T6 |
| `stalker_step_wood_02` | a + b | Deliver attempt 2 `KhHFDT4U5VF5eHNna5uu`, normal steps, no treatment | E1.1 (est. 137 Hz against 159 Hz; `FP` -3.4 dB); one onset; correlation with the other wood clips below 0.9 | 0 new | c with prompt P11, 3 attempts (2.33 each); then T6 |
| `stalker_step_carpet_03` | a + b | Deliver attempt 3 `u6gJsTOJZe0jLVx4hp3d`, normal steps, no treatment | E1.1 (est. 97 Hz against 152 Hz; `FP` -0.2 dB); one onset; correlation below 0.9 | 0 new | attempt 1 `7BVGIyAUXaKtU3BP6CJD` the same way; never attempt 2 (a rumble at -38 dBFS); then left out, carpet keeps `_01` and `_02` |
| `stalker_step_tile_01` | c | Prompt P1, then normal steps | E1.1 (player tile median est. 314 Hz); one onset; correlation below 0.9 | 3 (2.0 each) | T6 with the new attempt of highest `FP` as top; then left out |
| `stalker_step_tile_02` | c | Prompt P2, then normal steps | as `tile_01` | 3 (2.0 each) | T6; then left out |
| `stalker_step_concrete_01` | c | Prompt P3, then normal steps | E1.1 (player concrete median est. 254 Hz); one onset; correlation below 0.9 | 3 (2.0 each) | T6; then left out, concrete keeps `_02` |
| `stalker_step_concrete_03` | c | Prompt P4, then normal steps | as `concrete_01` | 3 (2.0 each) | T6; then left out |
| `door_locked_rattle_01` | a + b | Attempt 3 `XdCxF5rRqtv5qmow4Pqz` with treatment T2 | E1.4 count 2 or 3; first attack at 0.015 s or earlier; start of the loudest attack at 0.35 s or earlier; duration 0.40-1.00 s | 0 new | attempt 1 `Y5ZhVoofhf0Qf5ZGp7cU` with T2 (loudest attack allowed up to 0.60 s); then c with prompt P12, 2 attempts (3.33 each), T2; then left out (section 13) (superseded by Appendix F, F2) |
| `pipes_knock_01` | a + b | Assemble with treatment T3 from attempts 2 `W4422cUVtbUnfjLXVyIN` and 1 `lR6aJhMGKtkLBLyKzZIw` | E1.4 count 3, attacks at 0.000, 0.360 and 0.680 s (+/- 0.010); duration 1.30-1.80 s; the ambience rule of Appendix C (2 or more attacks) | 0 new | left out; section 13 row 4 |
| `flashlight_stutter_01` | c then b | Prompt P6; every attempt gets treatment T4 | Appendix C: above -20 dB for less than 80 ms (unchanged); one onset; envelope maximum within the first 15 ms of the file; raw sample peak at or above -30 dBFS | 3 (1.67 each) | T4 on old attempt 1 `fheGtFYpriRSWKshbGq2`, accepted on the Appendix C rule alone |
| `breath_fear_02` | b | Attempt 3 `vJxw9Qx0reKhtKCB7IMl` with treatment T1, then normal steps | voice rule unchanged: centroid 0.7-1.4 times the median of the nine; air ratio `10 * log10(E(8000-16000) / E(500-8000))` between -24 and -12 dB (the delivered breath clips: -23.5 to -12.7) | 0 new | T1 with -12 dB in place of -9 dB; then c with prompt P13, 2 attempts (6.67 each), no treatment; then left out, the group keeps `_01` and `_03` |
| `breath_hold_in_01` | c | Prompt P5, then normal steps | voice rule unchanged; body share `10 * log10(E(100-2000) / E(100-16000)) >= -5.0 dB` (delivered voice clips: -0.3 to -3.5; the three old attempts: -8.0 to -9.9); duration 0.25-0.60 s | 3 (2.0 each) | T7 on the attempt, old or new, with the lowest centroid; then left out (section 13 row 5) |
| `tension_high_01` | a | Process attempt 3 `KehqiwxcT2j3TWBuPOdj`, normal loop steps | E1.2 (est. at 80 ms: steps 0.032 and 0.097 against a local 95th percentile near 0.19); E1.3 at most 20.0 dB (est. 14-17); loop level as E5.3 | 0 new | c with prompt P14, 2 attempts (40 each); then left out (section 13). Attempts 1 and 2 are never used (raw RMS -41 and -38 dBFS) |
| `stalker_breath_rattle_01` | a | Process attempt 3 `2HPV5CdxsyLEQgOG7vtK`, normal loop steps | E1.2 (est. at 80 ms: step 0.004, slope 0.023 against about 0.029); the 250 ms RMS envelope of the loop swings 6 dB or more (it breathes) | 0 new | attempt 2 `NyOZ3lB30Ts4VcQE75hC`, E1.2 only; then c, 1 attempt with the unchanged prompt (26.67); then left out. Never attempt 1 (it fades in and out) |
| `amb_rain_01` | a | Process attempt 1 `pnVR7wcQ72G4CjPj29Hl`, normal loop steps | E1.2 (est. at 80 ms: steps 0.022 and 0.024, slopes 0.015 and 0.010, head and tail 0.03 dB apart); loop level as E5.3 | 0 new | attempt 2 `jgHoLa5u1YtlgqNna1qw`, then attempt 3 `KHNTWFICXTxcooyT0fVP`; then c, 1 attempt with the unchanged prompt (33.33); then left out |

Why each holds up on headphones:

- Wood and carpet steps: these attempts were heavy all along; only the statistic was wrong. Under a
  1100 Hz or 420 Hz filter, which is how the stalker is mostly heard, they keep their peak within 3.4 dB.
- Tile and concrete steps: a slap with nothing under 400 Hz reads as a child's foot, not as a body of that
  weight. The new prompts name the thump as the sound and the wet skin as its texture.
- Door rattle: attempt 3 holds two shakes 0.18 s apart, the second 10 dB over the first, and they now start
  on the tap instead of 0.3 s after it.
- Pipes: all three attempts are one clunk at t 0 with a clean 1.5 s decay; the rule was right to refuse
  them. Two takes of the same pipe alternating, falling 3 dB a knock with the third a shade lower, is what a
  water hammer does; nothing in it repeats exactly.
- Flashlight stutter: all three attempts are 0.3-0.5 s of crackle generated at -40 dBFS; the check was
  right. A 70 ms tick can not be mistaken for the buzz (200 ms or more).
- `breath_fear_02`: from 500 Hz to 8 kHz it matches `breath_fear_01` within 1-2 dB; only the band above
  8 kHz is 9-14 dB hotter. The shelf removes that hiss and nothing of the voice: same man, same distance.
- `breath_hold_in_01`: its band from 1 to 2 kHz, where the voice sits, is 2.5-4 dB under every delivered
  voice clip. No filter adds a body that is not there, so it is generated again.
- The three loops: a click is a step the surrounding signal does not make. Each seam step is now held to
  what the loop does by itself every 20th sample at that very place.

### E3. Treatments and prompts

**T1 air shelf.** Gain 0 dB up to 7000 Hz, falling linearly in dB over linear frequency to -9 dB at
9000 Hz, -9 dB above (`firequalizer=gain_entry='entry(0,0);entry(7000,0);entry(9000,-9);entry(22050,-9)'`),
applied to the decoded raw before the normal steps.

**T2 rattle cut.** On the trimmed raw: find the attacks (E1.4). Start the file 10 ms before the first
attack with a 5 ms fade-in; end it 0.42 s after the start of the last attack with an 80 ms raised-cosine
fade-out; then step 4.

**T3 pipe assembly.** `A` = attempt 2, `B` = attempt 1: each decoded to mono, trimmed (E1.5), started 2 ms
before its first sample above the threshold, cut at 0.90 s with a 150 ms raised-cosine fade-out, and
peak-normalised to 0 dBFS. `C` = `A` resampled to play at 0.96 speed (4 % lower and longer). Mix
`y(t) = A(t) + 0.708 * B(t - 0.360) + 0.501 * C(t - 0.680)`; then steps 3 and 4.

**T4 stutter cut.** Start 2 ms before the first onset; total length 70 ms; raised-cosine fade-out over the
last 40 ms; then step 4.

**T5 tick cut.** Start 3 ms before the sample peak with a 2 ms fade-in; total length 90 ms; raised-cosine
fade-out over the last 60 ms; then step 4.

**T6 step layering** (last resort for a stalker step; no credits). `body` = the named delivered stalker
step multiplied in the FFT domain by `1 / (1 + (f / 300)^4)`; `top` = the failed attempt with the highest
`FP`, multiplied by `(f / 300)^4 / (1 + (f / 300)^4)`; both peak-normalised to 0 dBFS and aligned so their
first onsets coincide within 1 ms. `y = body + g * top`, `g` the largest of -3, -6, -9, -12 dB for which
E1.1 passes; then steps 2 to 4. Accept on E1.1, one onset and correlation below 0.9 with the other clips of
its group. Bodies: `stalker_step_tile_01` <- `stalker_step_concrete_02`; `stalker_step_tile_02` <-
`stalker_step_carpet_01`; `stalker_step_concrete_01` <- `stalker_step_carpet_02`;
`stalker_step_concrete_03` <- `stalker_step_carpet_01` resampled to 0.92 speed; `stalker_step_wood_01` <-
`stalker_step_stairs_01`; `stalker_step_wood_02` <- `stalker_step_stairs_02`. It holds up because a heavy
bare step on a hard floor is exactly these two layers: the weight landing and the skin meeting the surface.

**T7 voice tilt.** `firequalizer` with `entry(0,0);entry(3500,0);entry(7000,-G);entry(10000,-2G);
entry(22050,-2G)`, `G` the smallest of 3, 6, 9, 12 dB for which the voice rule gives a ratio of 1.30 or
less; accept on the voice rule alone.

**T8 ring fade.** Multiply by a gain that is 0 dB up to 0.30 s and falls linearly in dB to -40 dB at the
end of the file.

Prompts. Wording rules learned from the ledger: the first sound noun decides what comes back ("deep thud",
"thump" and "boom" gave `C_T` 92-134 Hz; "slap", "click" and "scrape" gave 320-775 Hz); level words
("tiny", "very quiet", "small", "soft", "faint") give raws at -30 to -40 dBFS whose noise is then
normalised up, so none is used; one sound per prompt.

P1 `stalker_step_tile_01` - the thud is the sound, the wet smack its texture; no "slap", no "click":

```
Single very heavy bare footfall on a tile floor, deep resonant thud with a wet smack, close-mic
```

P2 `stalker_step_tile_02` - "deep low thump" replaces "damp slap"; different words so the two tile clips differ:

```
Single slow heavy barefoot step on ceramic kitchen tile, deep low thump, damp skin, close-mic
```

P3 `stalker_step_concrete_01` - built like the carpet prompt that gave 99 Hz; "scrape" is gone:

```
Single very heavy bare footfall on a concrete floor, deep dull thud, floor shuddering
```

P4 `stalker_step_concrete_03` - "deep muffled thump" replaces "low flat slap":

```
Single slow heavy barefoot step on a stone cellar floor, deep muffled thump, damp skin, close-mic
```

P5 `breath_hold_in_01` - "gasp" is the noun of both in-family clips (`breath_gasp_01`, `player_startle_01`);
"inhale" as the noun gave a hiss three times:

```
Short gasp for air, quick sharp intake of breath cut off abruptly, adult man, close-mic, dry
```

P6 `flashlight_stutter_01` - no level words, one event:

```
Single sharp electrical tick, one short dry spark snap, close-mic
```

P7 `casing_soft_01` (E4.6) - "soft dull tap" gave noise at -36 dBFS; a thud is named instead:

```
Single brass shell casing landing on thick carpet, one muffled thud, close-mic, dry
```

P8 `footstep_tile_03` (E4.6) - "one" tap, and "bright short" is gone:

```
Single hard-soled footstep on a tile floor, one crisp hard tap, close-mic, dry
```

P9 `ear_ring_01` (E4.6) - "continuous" and "one whine"; "tinnitus ... ringing" came back as beeps:

```
Continuous high-pitched ear ringing, one thin steady sine whine, slowly fading out
```

Used only if the E2 row sends you there:

P10 `stalker_step_wood_01`:

```
Single slow very heavy bare footfall on old wooden floorboards, deep booming thud, dry
```

P11 `stalker_step_wood_02`:

```
Single slow heavy bare footfall on a hollow wooden floor, deep resonant thump, dry
```

P12 `door_locked_rattle_01`:

```
Locked door knob rattled hard, two quick loud metal clacks, close-mic, dry
```

P13 `breath_fear_02`:

```
Single unsteady frightened breath, shaky inhale then exhale through the mouth, adult man, close-mic, dry
```

P14 `tension_high_01` - "drone" and "tremolo", the two words that invite a pitched pulsing tone, are gone:

```
Harsh continuous metal grinding, rough dissonant scraping noise, steady and even
```

### E4. Delivered clips to re-process or re-check

Do E4.1 and E4.2 first (both from the raw attempt already delivered, no credits), then the checks.

**E4.1 Re-process under E1.5** every delivered one-shot whose decoded raw peak is below -20 dBFS. By my
measurement that is: `pistol_draw_01`, `flashlight_buzz_01`, `pickup_ammo_01`, `peek_creak_01`,
`breath_fear_03`, `foot_scuff_01`, `pickup_battery_01`, `breath_fear_01`, `tap_drip_01`,
`flashlight_die_01`, `house_settle_01`, `pant_winded_01`, `door_creak_fast_01`, `light_switch_01`,
`door_creak_slow_02`, `creak_tread_02`, `note_pickup_01`, `stalker_click_02`, `bulb_flicker_01`,
`escape_door_creak_01`, `stalker_inhale_02`, `creak_board_02`, `stalker_hand_drag_01`,
`footstep_concrete_02`, `stalker_step_carpet_01`, `under_bed_slide_01`, `breath_gasp_01`,
`door_creak_slow_01`, `stalker_hiss_01`, `pant_winded_02`, `pickup_key_01`, `stalker_step_concrete_02`,
`padlock_skitter_01` (the tool's own peak measurement decides the list). Acceptance: every check the clip
passed before, and the last envelope frame before the fade-out is at or below -30 dB, unless the raw
download itself ends there. Measured loss that prompted this: `pickup_ammo_01` ends at -16 dB with its
second clink and a tail down to -30 dB still to come; `peek_creak_01` is cut at -17 dB at both ends.

**E4.2 Re-process under E1.6** every delivered clip of a cue group whose first onset is later than
0.015 s. From the ledgers these are at least: `bank_smash_01` (0.57 s), `door_slam_01` (0.68),
`stalker_stir_01` (0.91), `board_break_free_02` (0.58), `board_break_free_01` (0.34), `door_shove_01`
(0.28), `wood_splinter_01` (0.23), `sting_spotted_01` (0.16), `stalker_snarl_01` (0.14),
`footstep_debris_02` (0.13), `window_rattle_01` (0.13), `cellar_door_burst_01` (0.12), `death_crack_01`
(0.11), `battery_slide_01` (0.11), `padlock_skitter_01` (0.10), `pickup_pistol_01` (0.07),
`cabinet_snap_01` (0.07), `stalker_shriek_01` (0.07), `stalker_attack_01` (0.06), `footstep_concrete_03`
(0.06), `flashlight_cap_01` (0.06), `footstep_carpet_02` (0.04), `closet_door_01` (0.03). Acceptance:
first onset at 0.015 s or earlier and every check the clip passed before. What is removed lies 30 dB or
more under each clip's peak, so nothing that could be heard beside the hit is lost.

**E4.3 Re-check under E1.1** (after E4.1): `stalker_step_wood_03`, `stalker_step_carpet_01`,
`stalker_step_carpet_02`, `stalker_step_concrete_02`, `stalker_step_stairs_01`, `stalker_step_stairs_02`,
`stalker_step_debris_01`. All are expected to pass (est. `C_T` 134, 99, 92, 154, 226, 217, 449 Hz against
player medians 159, 152, 152, 254, 243, 243, 690 Hz; `FP` -0.1 to -2.3 dB, debris -8.8 dB);
`stalker_step_stairs_01` has the smallest margin (7 %). A clip that fails keeps its file and gets up to 2
attempts with its unchanged prompt. The two that "only just passed" the old rule, `stalker_step_carpet_02`
and `stalker_step_concrete_02`, pass this one with room to spare and need nothing else.

**E4.4 Re-check under E1.3:** `tension_low_01` (the tool reads 19.56 dB: it passes, and a pass by 0.44 dB
is a pass) and `death_drone_01` (14.84 dB). No file changes.

**E4.5 Re-check under E1.4:** `shutter_knock_01` (est. two knocks, 0.02 and 0.35 s) and `heartbeat_01`
(est. one attack). A clip that fails keeps its file and gets up to 2 attempts with its unchanged prompt.

**E4.6 Delivered clips ruled individually** (a measurement shows the file is not what its use needs):

| Clip | Kind | Measurement | Instruction | Acceptance | Attempts allowed | If it still fails |
|---|---|---|---|---|---|---|
| `metal_tick_01` | b | the tick is followed by 0.45 s of noise only 8-16 dB under it (raw peak -37 dBFS); the heater and the furnace would puff with every tick | treatment T5 on its raw attempt | one onset; duration 0.085-0.095 s; envelope 50 ms after its maximum at or below -12 dB | 0 new | keep the current file, report it |
| `casing_soft_01` | c | no tap: over the whole 0.36 s the level stays within 12 dB of its maximum (raw peak -36 dBFS) | prompt P7, normal steps | one onset; envelope maximum minus envelope median of the file >= 15 dB; raw peak at or above -30 dBFS | 3 (1.67 each) | remove the file: section 13 plays `casing_hard` at -6 dB |
| `footstep_tile_03` | c | two events: a tap at 0-20 ms, a dip of 25 dB, then a louder scrape from 0.08 to 0.42 s; one step in three on tile would sound double | prompt P8, normal steps | one onset and E1.4 count 1; correlation below 0.9 with the other tile clips | 3 (1.67 each) | remove the file: tile keeps `_01` and `_02` |
| `ear_ring_01` | c | four bursts with gaps down to -54 dB (onsets at 0.005, 0.085, 0.58, 1.06 s), not one fading tone | prompt P9, normal steps; if only the last condition fails, apply T8 and measure again | one onset; no envelope frame below -30 dB between 0.05 and 1.00 s; the last 0.3 s at least 10 dB under the first 0.3 s (RMS) | 2 (10.0 each) | remove the file: section 13 row 1, nothing plays and duck D2 stays (superseded by Appendix F, F2) |

**Examined, no ruling** (nothing measured against them): `heartbeat_01` (one thump; the bump at +0.13 s
is 18-22 dB down in the raw as well, so nothing was lost, and the spec allows one); `casing_hard_01` (three
bounces at 0, 0.06, 0.13 s); `window_rattle_01`; `padlock_rattle_01` (one clank with a 0.5 s ring: what a
hasp does when the door is jolted once); `stalker_retreat_01` and `stalker_breath_close_01` (separate
phrases with real gaps); `deadbolt_turn_01` (the bolt lands 0.70 s into a 1.5 s hold: it is not a cue
clip); the short clips `door_latch_01`, `drawer_shut_01`, `pistol_dry_01`, `flashlight_click_01` (each has
decayed 30 dB or more before its end); the long tails (`bulb_burst_01` and others: no harm measured).

### E5. The tool's four departures

1. **Drone check on a +/- 1/6-octave local median, below the Vorbis cut: accepted**, and written as E1.3.
2. **Seam check at exactly 0.02 with the percentiles stored: corrected** by E1.2. Keep storing the data.
3. **Loop level by lowering the RMS, not raising the -6 dBFS peak limit: accepted.** The peak limit wins;
   a loop that then sits below -20 dBFS RMS is reported with its RMS and nothing else is done to it.
4. **A clip flagged by a group check keeps its current game file until a passing attempt replaces it:
   accepted**, and extended to the whole pass (the replacement rule at the top). The only files removed
   without a replacement are the three named in E4.6.

### E6. Credits

Expected spend: **about 45 credits**. Planned generations, if every clip needs all its attempts: four
stalker steps 24.0, `breath_hold_in_01` 6.0, `flashlight_stutter_01` 5.0, `casing_soft_01` 5.0,
`footstep_tile_03` 5.0, `ear_ring_01` 20.0 = 65.0. If every "if it still fails" branch is also taken (wood
steps 14.0, door rattle 6.7, `breath_fear_02` 13.3, `tension_high_01` 80.0, breath rattle 26.7, rain 33.3,
failed re-checks about 14) the pass reaches about 255, under the 500 limit. Stop rules: generation in this
pass ends when its ledger reaches 450 credits, and nothing starts with the account below 3,100. Sound
effects model only; never a music model.

---

## Appendix F - rulings on the last open sounds

148 of 150 clips are in the game. This appendix rules on the two that are not (`door_locked_rattle_01`,
`ear_ring_01`), on the two cue clips whose E4.2 re-process was rejected and whose late file is still in the
game (`door_shove_01`, `cabinet_snap_01`), and records two examinations that end without a ruling. As in
Appendix E the figures quoted as evidence are ffmpeg measurements of the raw downloads and of the delivered
files ("est."); **the tool's own measurement decides every acceptance**, and nothing here needs ears.
Attempt numbers are the ledger's `n`.

Routes: a = amended check; b = existing material with a fixed treatment (no credits); c = new prompt;
d = synthesised by the tool from tones (last resort; the report must say "synthesised - tell the owner");
f = deliberate fallback (a `fallback_groups` row, F4). Every row of F2 ends in one of two named states: **a
delivered file** or **the fallback row of F4**. No branch ends in silence.

Order of work: 1. add the two new rows of F4 to the `fallback_groups` export - no audio work, and from that
moment neither group is silent and the strict audit has no "silent" line for them, whatever happens below;
2. implement F1 and the treatments of F3; 3. the a and b routes of F2 (no credits); 4. generate only where
a row sends you there; 5. `check` over everything, then the strict audit. A route that fails its acceptance
is closed in the ledger with its measurements (`rejected` for b and d, `reroll` for c), changes no game
file, and the next route of its row starts at once. Nothing in a row is left to choose.

### F1. Amended rules

Envelope, onset, attack and `E(a-b)` are those of Appendix C step 2 and of E1. One envelope hop is 110
samples at 44.1 kHz (2.5 ms).

**F1.1 Cue cut after the high-pass** (replaces, in E1.6, the words "measured on the trimmed raw" and the
place of the cut; the list of cue groups, the 5 ms fade-in and the acceptance stay as they are). For a clip
of a cue group the steps run in this order:

1. decode and trim (E1.5);
2. `highpass=f=30` on the whole trimmed signal;
3. envelope and first onset of that high-passed signal;
4. the file starts exactly four envelope hops (440 samples, 9.98 ms) before the first sample of the onset
   frame - at sample 0 if the onset comes earlier than that - with the 5 ms raised-cosine fade-in;
5. steps 2 and 3 of Appendix C (onset count, tail) with the E1.5 fade-out;
6. peak-normalise to -3 dBFS. The high-pass of step 4 of Appendix C is not applied a second time.

Acceptance, unchanged: the first onset of the delivered file, measured on the file as written, is at
0.015 s or earlier. If it is later, cut the same high-passed signal again with the start moved later by
(measured first onset - 0.010 s), rounded down to whole hops, and measure again; at most two such
corrections, then the attempt fails.

Why the old rule misjudges: E1.6 placed the cut on the un-filtered signal and judged the file after the
high-pass, so the two measurements were made on different signals, and on envelope frames one sample apart
(the 441 samples of "10 ms" are not a whole number of hops). `door_shove_01` (est., 5 ms frames every
2.5 ms, dB re peak): un-filtered, the frames from 0.435 to 0.445 s read -30.4, -29.1, -30.5, -27.0, -16.5;
the high-pass raises the sample peak by 0.96 dB and takes the rumble out of the lead, the same frames then
read -32.1, -30.8, -33.0, -28.3, -19.2, and the first frame above -30 dB comes 5 to 7.5 ms later. The cut
was placed 10 ms before a crossing that the delivered file does not have. `cabinet_snap_01`: for 17 ms
before the snap a precursor sits at -30.3 to -32.7 dB, within 0.3 dB of the threshold; it counted as the
onset on one frame grid and not on the other. Under the replacement rule both rejections kept the old
files in the game: 0.28 s late in place of 0.0175 s, and 0.07 s in place of 0.020 s. What the rule still
catches: any lead-in before the sound - the limit is still 0.015 s, on the delivered file. Because the cut
is now a whole number of hops before the measured frame, the frames of the delivered file are the frames
that were measured, and the onset lands at 0.010 s. Used for `door_shove_01` and `cabinet_snap_01` now and
for every cue clip processed from here on; cue clips already delivered with a first onset at 0.015 s or
earlier are not re-processed. Treatments T9, T2b, T10 and T11 use the same order: high-pass, measure, cut a
whole number of hops before the frame, no second high-pass.

**F1.2 Replacement rule** (replaces the replacement rule at the top of Appendix E; this is the rule in
full). A new or re-processed file replaces a game file only if it passes every check that applies to it;
until then the current game file stays and the clip is reported (E5.4). One exception: for a clip of a cue
group whose game file has its first onset later than 0.015 s, a candidate that passes every other check
that applies to it, and whose first onset is at least 0.010 s earlier than the game file's, replaces the
game file although it misses 0.015 s. The clip is then reported as "E1.6 not met: first onset X s" and
stays on the report until a file passes. Why the old rule misjudges: it compared a candidate with the limit
only, never with the file it would replace, so a candidate 2.5 ms over the limit lost to a file 265 ms over
it. What it still catches: a candidate that is no better, or that fails anything else. The limit is not
moved and the miss stays on the report.

### F2. The rulings

| Clip | Routes in order | Exact instruction | Acceptance (tool's measurement, on the delivered file) | Attempts allowed | Final state if all fail |
|---|---|---|---|---|---|
| `door_locked_rattle_01` | b, then c, then f | b: treatment T9, assembled from attempt 6 `8sKWtbB5zKNJSNoppgnJ` and attempt 7 `eOB69fMHVAm5tUVa47mt`. If T9 is rejected - c: write prompt P16 into the manifest and set `duration_seconds` to 1.5 (`prompt_influence` stays 0.5); every attempt gets treatment T2b | b: E1.4 count 2, attacks at 0.010 and 0.310 s (+/- 0.015); the first attack is at 0.015 s or earlier and is the loudest; first onset at 0.015 s or earlier; duration 0.55-0.80 s; the envelope maximum between 0.290 and 0.450 s is 1.0 to 6.0 dB under the envelope maximum between 0 and 0.160 s; the correlation between the samples before 0.290 s and the samples from 0.290 s on is below 0.9 (the tool's normalised cross-correlation maximum, as for variations). c: E1.4 count 2 or 3; first attack and first onset at 0.015 s or earlier; start of the loudest attack at 0.35 s or earlier; duration 0.40-1.00 s; raw sample peak at or above -30 dBFS | b: 0 new. c: 2 (5.0 each) | f: the F4 row plays (`door_latch`, +8 dB, pitch 0.85); the clip stays `left_out` and is reported "fallback by ruling F2" |
| `ear_ring_01` | b, b, c, d, then f | b: treatment T10 on attempt 3 `o4DJohpv72N5AZBfpKqR`. If rejected - b: T10 on attempt 2 `jBIMhSHJoUP5znvo3Cvl`. If rejected - c: write prompt P15 into the manifest (`duration_seconds` 3.0 and `prompt_influence` 0.5 stay); every attempt gets treatment T11. If both fail - d: treatment T12, reported "synthesised - tell the owner" | every route: R1 to R6 of F3. c also: raw sample peak at or above -30 dBFS | b: 0 new. c: 2 (10.0 each). d: 0 new | f: the F4 row plays (`breath_pressure`, -6 dB, pitch 1.5), duck D2 unchanged; the clip stays `left_out` and is reported "fallback by ruling F2" |
| `door_shove_01` | a + b | re-process attempt 1 `frQGTzOM1gL2RdOBHL3Z` under F1.1; everything else as the normal steps for a single-hit cue clip | first onset at 0.015 s or earlier (est. 0.010); exactly one onset; every check the clip passed before | 0 new | a delivered file in every case. F1.2: of the F1.1 result and the E1.6 result (ledger attempt 2, first onset 0.0175 s; made again if its staged file is gone) the one with the earlier first onset replaces the game file, reported "E1.6 not met: first onset X s". If neither passes its other checks the current file (0.28 s) stays and is reported |
| `cabinet_snap_01` | a + b | re-process attempt 1 `jAEFg1AQZNRu0UxIWBQo` under F1.1; everything else as the normal steps for a cue clip | first onset at 0.015 s or earlier (est. 0.010); every check the clip passed before | 0 new | a delivered file in every case. F1.2 as for `door_shove_01` (E1.6 result: ledger attempt 2, 0.020 s; current file: 0.07 s) |
| `tension_high_01` | none | no action (F5) | - | 0 | the delivered loop stays |
| `door_creak_slow_01`, `stalker_hiss_01`, `stalker_step_concrete_02`, `pickup_key_01` | none | no action (F5) | - | 0 | the delivered files stay |

Why each holds up on headphones:

- `door_locked_rattle_01`: every sound in it is a generated clack of this very prompt; the gesture (a double
  clack 70 ms apart, the second 3 dB down) is copied from the model's own attempt 3; the second try is
  neither a copy nor a pitched copy of the first (opposite re-tuning, other spacing, other balance); and
  the tap is answered by the loudest clack within 20 ms.
- `ear_ring_01`: a steady whine has no direction in time. Played backwards it is the same whine and only
  its level curve turns round, so the model's 2 s swell becomes the fade the prompt asked for: at level
  within 0.2 s, held for a second, 8 dB down at 1.6 s, gone by 2.5 s - the release time of duck D2.
- `door_shove_01`, `cabinet_snap_01`: the same takes that are in the game now, minus a lead that lies 30 dB
  or more under the hit. The bang moves 0.27 s (the snap 0.06 s) earlier: onto the door's movement and
  onto the creak layered with it (4.1), which is what makes a shove a location tell.

### F3. Treatments and prompts

**T9 rattle assembly** (`door_locked_rattle_01`, route b). Parts: `A` = attempt 6 `8sKWtbB5zKNJSNoppgnJ`,
`B` = attempt 7 `eOB69fMHVAm5tUVa47mt`. Each is decoded to mono, trimmed (E1.5), high-passed at 30 Hz,
started four envelope hops (440 samples) before the frame of its first attack (E1.4, measured on that
high-passed signal; at sample 0 if earlier), cut to a total length of 0.300 s with a 5 ms raised-cosine
fade-in and an 80 ms raised-cosine fade-out, and peak-normalised to 0 dBFS. `A2` = `A` resampled to play
at 1.05 speed (5 % higher and shorter); `B2` = `B` resampled to play at 0.95 speed (5 % lower and longer);
resampling as in T3. Mix

`y(t) = A(t) + 0.708 * B(t - 0.070) + 0.708 * A2(t - 0.300) + 0.501 * B2(t - 0.365)`

then step 3 and peak-normalisation to -3 dBFS (no second high-pass). The report lists the clip as
"assembled from two generated takes". What it is: two tries of the handle, each a double clack (the handle
against its stop, then the latch against the strike plate), the second try 3 dB down, a little quicker
(65 ms) and with its two elements re-tuned in opposite directions. E1.4 counts each double as one attack
(its second clack starts inside the 120 ms of rule iii), so the count is 2 and E1.4 stays as written.

Where the numbers come from (est.): the model made this double itself once, in attempt 3 - two clacks at
0.510 and 0.579 s, the second 3 dB under the first, behind 0.2 s of fumbling that would put the loud part
0.2 s after the tap. `A` and `B` are each one clean clack: 5 ms RMS maximum 11 dB under the sample peak,
19 to 20 dB down 75 ms after the maximum, raw peaks -7.5 and -9.5 dBFS (the two loudest of the five
attempts); with their levels matched, their energy in six bands from 30 Hz to 16 kHz agrees within 3.5 dB:
the same hardware struck twice. A dry run of the mix with these parts gives attacks at 0.010 and 0.3125 s,
the second try 3 dB under the first, the floor before it at -50 dB, and an end near 0.65 s.

**T2b rattle cut, at most three attacks** (`door_locked_rattle_01`, route c only). On the trimmed,
high-passed raw: attacks (E1.4) at `a1 < a2 < ...`. Kept: the attacks that start within 0.58 s of `a1`, at
most the first three. Start four envelope hops before the frame of `a1` with a 5 ms raised-cosine fade-in.
End 0.42 s after the start of the last kept attack - or 10 ms before the start of the next attack that is
not kept, or at the end of the raw, whichever comes first - with an 80 ms raised-cosine fade-out.
Peak-normalise to -3 dBFS.

**T10 ring reverse** (`ear_ring_01`, route b). Decode the attempt to mono; trim (E1.5); reverse the order
of the samples; high-pass at 30 Hz; `k` = the first envelope frame of that signal at -18 dB or more; start
four envelope hops before frame `k` (at sample 0 if earlier) with a 30 ms raised-cosine fade-in; step 3;
a 150 ms raised-cosine fade-out in place of the 20 ms one; peak-normalise to -3 dBFS. No T8: the take's
own curve is the fade. The report lists the clip as "generated take, reversed in time". Evidence (est.,
attempt 3, forward): a band of noise 1 kHz wide around 10.3 kHz that rises from -54 dB at 0.4 s to a
plateau of -11 dB from 2.0 to 2.75 s, with no 5 ms frame of the plateau below -21 dB; attempt 2 is the
same shape. Both failed E4.6 for the right reason - they are swells - and nothing but their direction is
wrong. Reversed and cut (est., attempt 3): lowest frame between 0.05 and 1.00 s about -24 dB; 0.25 s
blocks -14.6, -11.0, -11.0, -11.7, -13.9, -15.0, -19.5, then about -28, -36, -46; out-of-band energy 12 dB
under the whine; length about 2.5 s.

**Ring acceptance R1-R6** (every route of `ear_ring_01`; replaces the three conditions of its E4.6 row -
R2 and R3 are those conditions unchanged, R1 is stricter, R4 to R6 are added, nothing is relaxed):

- R1 exactly one onset, at 0.030 s or earlier;
- R2 no envelope frame below -30 dB between 0.05 and 1.00 s;
- R3 the last 0.3 s at least 10 dB under the first 0.3 s (RMS);
- R4 it fades and never swells: `r[i]` = RMS in dB of the i-th consecutive 0.25 s block (i from 0; an
  incomplete last block is ignored); `r[i] <= r[i-1] + 2.0 dB` for every i >= 3;
- R5 it is a whine: on the averaged magnitude spectrum of E1.3 (8192-point Hann frames, 50 % overlap),
  `f_p` = the frequency of the largest bin between 1500 and 16000 Hz; `f_p >= 3000 Hz` and
  `10 * log10(E(f_p / 1.19 - f_p * 1.19) / E(100-16000)) >= -3.0 dB`;
- R6 duration 2.00-3.00 s.

**T11 struck ring cut** (`ear_ring_01`, route c only). Decode to mono; trim (E1.5); high-pass at 30 Hz;
start 40 ms after the first sample of the first onset frame (the strike itself is left out) with a 30 ms
raised-cosine fade-in; if more than 2.60 s is left, cut at 2.60 s; step 3; a 150 ms raised-cosine fade-out
in place of the 20 ms one; peak-normalise to -3 dBFS. If R3 or R4 are the only conditions that fail, apply
T8 once and measure again.

**T12 synthesised ring** (`ear_ring_01`, route d only; the one sound in this game that a plain decaying
tone can honestly be). 44.1 kHz, mono, 2.500 s:

`s(t) = sin(2 * pi * 6180 * t) + 0.25 * sin(2 * pi * 6040 * t) + 0.25 * sin(2 * pi * 6330 * t)`

multiplied by a gain that is 0 dB up to 0.40 s and falls linearly in dB to -40 dB at 2.50 s; then a 30 ms
raised-cosine fade-in and a 150 ms raised-cosine fade-out; peak-normalised to -3 dBFS; 16-bit WAV at the
manifest path. It meets R1 to R6 by construction (R2: about -19 dB at 1.00 s). The ledger records it as an
attempt without a generation id and the report lists the clip as **"synthesised - tell the owner"**.

Prompts. Used only if the F2 row sends you there. What the ledger adds to the wording rules of E3: a count
with a plural noun returns one hit ("two quick loud metal clacks" twice, "three dull metallic clunks"
three times); what returned separate hits was an object loose in its frame and a verb that repeats -
`window_rattle_01` ("rattled in its frame ... dull wood knocks": three knocks 135 and 195 ms apart in a
1.0 s clip) and `shutter_knock_01` ("knocking twice against a wall": two knocks 0.33 s apart). A sound
described as "fading" comes back as a level ramp in either direction (P9 swelled twice); a struck object
can only decay.

P15 `ear_ring_01` - a struck source instead of a "fading" one; no "ear", no "tinnitus" (beeps), no
"continuous ... fading out" (swells); no size word ("small" is one of E3's level words):

```
Steel tuning fork struck once, one thin pure high-pitched ringing tone, long slow decay, close-mic, dry
```

P16 `door_locked_rattle_01` - built like the window prompt: the door loose in its frame, a verb that
repeats, no count before a plural noun; 1.5 s instead of 1.0 s because no rattle attempt began before
0.19 s and none had room for a second shake:

```
Locked wooden door pulled hard and rattled in its frame, metal latch knocking twice against the strike plate, close-mic, dry
```

### F4. `fallback_groups` in full

The export of the audio backend holds these rows (the table of section 13 plus two; tech.md 4.1 carries a
copy of the table, which gains the same two rows - an ask to the Technical Director of the B2.13 kind).
The two new rows are standing rows like the other eight: `Sfx` uses a row only while every file of the
group is missing, so a delivered file silences its row again. The noise event of a fallback keeps the
loudness of the missing group (0.30 for the rattle).

| Missing group | Plays instead | Level / pitch |
|---|---|---|
| `pickup_ammo`, `pickup_pistol` | `pickup_battery` | 0 dB |
| `casing_soft` | `casing_hard` | -6 dB |
| `stalker_attack`, `stalker_retreat` | `stalker_shriek` | 0 dB |
| `ui_note_close` | `note_pickup` | 0 dB |
| `wood_splinter` (a closet torn open, the second cellar blow, a door burst in a chase) | `door_shove` | -3 dB |
| `board_drop` | `drawer_shut` | pitch 0.7 |
| `door_locked_rattle` (new) | `door_latch` | +8 dB, pitch 0.85 |
| `ear_ring` (new) | `breath_pressure` | -6 dB, pitch 1.5 |

- `door_locked_rattle` -> `door_latch`: the handle of these very doors turned against a lock - one hard
  latch clack. +8 dB puts it at the -8 dB of the 0.30 row (`door_latch` is a -16 dB clip); pitch 0.85
  makes it the heavier turn of a handle that does not give; the back door (caller pitch 0.8) lands at 0.68.
  Never `padlock_rattle`, although it shares the brief's row: every rattle of 0.30 can earn an S1 stir, and
  the stir plays `padlock_rattle` from the cellar door 0.35 s later (8.2) - the same recording twice within
  half a second is heard as an echo.
- `ear_ring` -> `breath_pressure`: the only other inner-ear sound in the game, on the same bus (`Body`,
  2D) and at the same clip level (-14 dB). At pitch 1.5 it lasts 1.9 s and ends inside the 2.9 s of duck
  D2. It can not collide with its own use: the pistol is holstered in every hiding spot (4.7), and breath
  is only held there. This row replaces "nothing plays" of the cut order for `ear_ring` only; the other
  three P2 groups have their files and keep their line.

### F5. Examined, no ruling

**`tension_high_01`, delivered 4 dB under the loop level target: no action.** RMS is the wrong yardstick
for a signal whose energy sits where the ear is most sensitive. ffmpeg `ebur128`, integrated: -19.0 LUFS
for `tension_high_01` (RMS -24.3 dBFS, peaks at the -6 dBFS limit), against -23.5 LUFS for `tension_low_01`
(RMS -20.0) and -19.9 to -21.1 LUFS for the four loops that sit on the -20 dBFS target (both room tones,
fridge, furnace). At the chase targets of section 10 (L2 -5 dB, L1 -14 dB) the grind lands at -24.0 LUFS,
13.5 LU over the drone under it: the game's use does not suffer, and raising it would need a limiter on
its peaks. E5.3 stands; `layer_targets` stays the owner's tunable.

**The four clips the tool left out of E4.1 (`door_creak_slow_01`, `stalker_hiss_01`,
`stalker_step_concrete_02`, `pickup_key_01`): no action.** The lists differed because I summed the two
channels at 0.5 each and the tool's decode sums them at 0.707, so its raw peaks read 3.0 dB higher than
mine: -19.7, -19.3, -18.0 and -17.6 dBFS. E4.1 said the tool's measurement decides, and it was right to:
for a raw peak of -20 dBFS or louder E1.5 gives -50 dBFS, the old threshold, so a re-process would change
nothing but the end fade, which these files have. Measured on the delivered files (est.): the last frame
before the fade-out lies 38, 34, 41 and 37 dB under the peak (limit of E4.1: 30), and the first onsets
are at 0.000, 0.0375, 0.000 and 0.000 s (`stalker_hiss_01` is not a cue clip).

**For the owner's ears** (on the phone, in Xogot; nothing here blocks the build): the locked door reads as
two tries of one handle, not as someone knocking; the ring after a shot is a thin whine near 10 kHz that
fades as the house comes back - if it is too high to be heard on the phone speaker, say so: a slower copy
of the same take is one more tool step and costs nothing.

### F6. Credits

Expected spend: **0 credits**. Every row starts with a route that costs nothing and is expected to pass.
If every c branch is taken: `door_locked_rattle_01` 2 x 5.0 = 10.0 and `ear_ring_01` 2 x 10.0 = 20.0,
together **30.0** at most, a tenth of the 300 credits this pass may spend. Stop rules: generation in this
pass ends when it has spent 300 credits, and nothing starts with the account below 3,100 (about 6,079
remain). Sound effects model only (`eleven_text_to_sound_v3`); never a music model.
