# NOT A SOUND - Sound Direction (v1)

Author: Sound Director. This document and `sfx_manifest.json` own every sound, the bus layout, the mix and
the audio behaviour rules. Mechanics, numbers and ids come from `brief.md` (it wins on those); code
structure and APIs come from `tech.md` (it wins on those). Where this file names a mechanism it uses
tech.md's words (`Sfx.play_noise`, `SfxEmitter3D`, `RoomVolume`, cues) and only supplies names and values.

The owner's standard: **nothing that would make a sound is silent.** The house is the instrument. There is
no music anywhere; every file is an ElevenLabs sound effect (`eleven_text_to_sound_v3`) listed in the manifest.

---

## 0. Ground rules

1. **Three kinds of call.** Every table below marks each sound as one of:
   - **EVENT** - `Sfx.play_noise(group, position, source[, loudness])`. The player hears it and the stalker
     can hear it. Every EVENT is a row of brief 6.3 and carries that row's loudness, nothing else.
   - **LAYER** - `Sfx.play(...)`. An extra clip that decorates an EVENT at a fixed time offset (a latch
     before a creak, a casing tail). It never emits a noise event: the EVENT it belongs to already did.
   - **WORLD** - a sound of the stalker or the house (`Sfx.play`, `play_on`, `play_loop_on`, emitters).
     Manifest `noise_loudness` 0.
2. **No invented loudness.** The only loudness values in the game are those of brief 6.3. One sound of the
   player's exists that the brief has no row for (a turn scuff, `foot_scuff`): it uses 0.02, the brief's
   lowest row (stance change). Two actions reuse an existing row: trying `door_front` by hand without the
   tool or key, and trying `back_door_utility`, are "locked door rattle" (0.30). Everything else new is a LAYER.
   (Game Director may veto these three; the sounds stay, only the noise changes.)
3. **Where sounds live.** Things the player does to the world are `3d` at the object (they pick up room
   reverb and occlusion). The player's own body and hand-held gear (breath, heartbeat, flashlight, pistol
   mechanics) are `2d`. Beds, tension and UI are `2d`. The gunshot and casings are `3d` at the muzzle / feet.
4. **Loudness honesty.** A sound that is louder to the stalker is louder to the ear. Clip `volume_db`
   starts from `20 x log10(noise_loudness) + 2 dB`, floored near -20 dB and trimmed by hand; section 12.3
   lists the result in order. Never reorder it when tuning: the player's ear is their noise meter.
5. **Offsets and variation.** A column headed "Clip dB" quotes the manifest `volume_db`. Every other
   "Level" / "Volume" value in sections 3-11 is an **offset** the caller passes to `Sfx` (`volume_db`
   argument) on top of the clip's own volume; "Pitch" is the `pitch` argument. Room-bed and tension tables
   give the layer's dB (those loops have clip volume 0). `Sfx` already avoids repeats inside a group and
   applies `pitch_random`; every footstep caller also adds a random +/-1.0 dB.
6. **Tunables.** Every number in this file that a script uses is an `@export` on the component that uses
   it, so the owner can tune by ear in Xogot. Bus volumes are tuned in the Audio panel.
7. **File delivery** (what the manifest values assume) is in Appendix C.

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
| 10 | `Gun` | `World` | 0 | none | shot, tail, casings, pistol mechanics |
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

Values for the exports on the root of `audio_runtime.tscn` (tech 4.1):

| Export | Value |
|---|---|
| `world_bus` | `World` |
| `ambience_bus` | `Ambience` |
| `tension_bus` | `Tension` |
| `unpaused_buses` | `[UI]` |
| `wall_bus`, `floor_bus` | empty (twin mode) |
| `wall_cutoff_hz` / `wall_gain_db` | 1100 / -6 |
| `floor_cutoff_hz` / `floor_gain_db` | 420 / -2 |
| `open_path_gain_db` | -2.5 |
| `hidden_cutoff_hz` | 1400 (per kind: closet 1400, locker 1100, under_bed 2200 - see 2.3) |
| `peek_cutoff_hz` | 5200 |
| `muffle_fade_s` | 0.35 |
| `ambience_fade_s` | 1.5 |
| `s2_duck_db` / `s2_duck_fade_s` | -50 / 0.3 (release over 4.0 s) |
| `tension_groups` | `{1: tension_low, 2: tension_high}` |
| `tension_levels` | tech 4.9 default (0 dormant, breakout, patrol, stagger, retreat; 1 investigate, search; 2 chase, attack) |

Extra values the twin filters need (not in tech.md's export list): wall filter `db` = FILTER_12DB,
`resonance` 0.5; floor filter `db` = FILTER_24DB, `resonance` 0.6.

3D players keep the engine's distance filter (`attenuation_filter_cutoff_hz` 5000,
`attenuation_filter_db` -24), `max_db` 3.0, `panning_strength` 1.0, and tech 4.3's
`unit_size = clamp(max_distance / 4, 1, 10)`. `max_distance` in the manifest was chosen with that rule in
mind; 2D clips carry `max_distance` 0.0 (ignored).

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
| Another room through open doors / archways, or up / down the open stairwell (`OPEN_PATH`) | clip's bus | none | -2.5 dB | source room's | clear, a little farther |
| Behind a wall or a closed / locked door (`BLOCKED`) | `<bus>.wall` | 1100 Hz, 12 dB/oct | -6 dB | none (dry) | dull thuds and murmurs: weight and rhythm survive, detail does not |
| Other level, not through the stairwell (`OTHER_FLOOR`) | `<bus>.floor` | 420 Hz, 24 dB/oct | -2 dB | none | only the thump: feet through the ceiling, blows from below |
| Player inside a `closet` | `World` filter | 1400 Hz, 12 dB/oct | 0 | unchanged | the world through a slatted door |
| Player inside the `locker` | `World` filter | 1100 Hz | 0 | unchanged | boxed in sheet metal |
| Player `under_bed` | `World` filter | 2200 Hz | 0 | unchanged | open at the sides, least muffled |
| Peeking (any kind) | `World` filter | 5200 Hz | 0 | unchanged | "clearer sound" (brief 7) |

The hiding filter moves over 0.35 s when entry finishes, when a peek starts / ends, and back to 20500 Hz
over 0.35 s on exit. If the backend supports only one hidden value, use 1400 Hz for all kinds. Never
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
| `carpet` | `footstep_carpet` | 2 | -18 | 0.024 / 0.08 / 0.192 | padded thump - the safe floor |
| `concrete` | `footstep_concrete` | 2 | -14 | 0.042 / 0.14 / 0.336 | dry, gritty, flat |
| `wood` | `footstep_wood` | 3 | -13 | 0.048 / 0.16 / 0.384 | hollow board thud |
| `tile` | `footstep_tile` | 3 | -12 | 0.054 / 0.18 / 0.432 | crisp hard tap |
| `stairs` | `footstep_stairs` | 2 | -10 | 0.066 / 0.22 / 0.528 | boxy, booming tread |
| `debris` | `footstep_debris` | 2 | -7 | 0.108 / 0.36 / 0.864 | brittle crunch (glass, plaster, splinters) |

The manifest holds the `walk` loudness; the caller multiplies by the brief's factor.

| State | Stride (m) | Interval (s) | Volume | Pitch | Layers on each step |
|---|---|---|---|---|---|
| `crouch_walk` | 0.7 | 0.64 | -10 dB | 0.94 | `cloth_rustle` +6 dB, 0.08 s after the step (LAYER) |
| `walk` | 1.0 | 0.45 | 0 dB | 1.00 | none |
| `sprint` | 1.5 | 0.33 | +6 dB | 1.05 | `cloth_rustle` +9 dB, pitch 1.15, on odd steps (LAYER); exertion breath (7.1) |
| `idle`, `crouch_idle`, `hiding` | - | - | - | - | no steps; scuffs below |

Rules:

- Alternate feet: odd steps pitch x 0.985, even steps x 1.015, on top of the clip's `pitch_random` 0.07.
- **No silent shuffling.** The stride accumulator never resets when the player stops. After a standstill of
  1 s or more the first step lands at half a stride, so starting to move is heard at once.
- **Creaky hazards** (LAYER in time, EVENT in noise - the brief gives them their own loudness): a step
  inside a `creaky_board` adds `creak_board` (0.08 / 0.30 / 0.45; -10 / 0 / +4 dB by state), inside a
  `creaky_tread` adds `creak_tread` (0.10 / 0.32 / 0.50). At most one creak per zone per 0.5 s. The creak
  starts with the step and outlasts it (1.0 s clips).
- **Stance change** (CROUCH, 0.25 s): `cloth_rustle`, EVENT 0.02. Crouching: pitch 0.95; standing: pitch 1.05.
- **Turning scuffs.** Standing (`idle` or `walk`), yaw change of 70 degrees or more within 0.6 s, cooldown
  1.2 s: `foot_scuff`, EVENT 0.02 (on `carpet` -6 dB, pitch 0.8; on `debris` play `footstep_debris` at
  -8 dB instead, still 0.02). Crouched: `cloth_rustle` at 0 dB as a LAYER (a crouched player stays silent to it).
- **Sprint stop.** When `sprint` ends by releasing the stick: `foot_scuff` +6 dB with the last step (LAYER).
- **Landing.** The brief has no jump or fall. If the player ever leaves the floor for 0.25 s or more, the
  landing plays the surface group at +4 dB, pitch 0.9, with the `sprint` loudness of that surface. The last
  stair tread onto the cellar floor or the kitchen is an ordinary step of the new surface.
- Rugs are their own `carpet` surface (tech 4.7): crossing a rug edge changes the group on that step.

### 3.2 Stalker: the player tracks it by its feet

Group = `stalker_step_<surface>` (hook `sfxp_footstep` = `stalker_step_`), WORLD, at its feet, bus
`StalkerFeet` (+2 dB), `max_distance` 26-32 m so it carries across the house and through walls (2.3).
Its steps are deliberately unlike the player's: bare, wet, very heavy, with a claw tick - never a boot.

| Surface | Group | Clips | Clip dB |
|---|---|---|---|
| `wood` | `stalker_step_wood` | 3 | -5 |
| `tile` | `stalker_step_tile` | 2 | -5 |
| `carpet` | `stalker_step_carpet` | 1 | -8 |
| `concrete` | `stalker_step_concrete` | 2 | -5 |
| `stairs` | `stalker_step_stairs` | 2 | -3 |
| `debris` | `stalker_step_debris` | 1 | -3 |

| State | Stride (m) | Interval at menace 1 / 3 (s) | Volume | Pitch | Tempo the player learns |
|---|---|---|---|---|---|
| `patrol` | 0.9 | 0.60 / 0.43 | 0 dB | 0.92 | slow, heavy, unhurried = it does not know |
| `listen` (sub-step) | - | - | - | - | **the steps stop dead** = freeze |
| `investigate` | 0.9 | 0.35 quiet, 0.26 alert | +2 dB | 1.00 | brisk = it is coming to look |
| `search` | 0.9 | irregular, 3-5 s between moves | -2 dB | 0.95 | a few steps, a stop, a few steps |
| `inspect` (sub-step) | - | one weight shift mid-way | -6 dB | 0.90 | silence beside you |
| `chase` | 1.4 | 0.33 | +6 dB | 1.08 | pounding = run or shoot |
| `stagger` | in place | 0.4-0.7 random | +2 dB | 0.85 | stumbling |
| `retreat` | 1.4 | 0.25 | +4 dB | 1.12 | fast and fading away |

- On the stair ramp it steps every 0.45 m in every state (about 9 steps down the flight) so that "the
  player hears every tread" (brief S6). Its steps add `creak_tread` (pitch 0.85, +3 dB) on treads 3, 6, 10
  and `creak_board` (pitch 0.85, +2 dB) on creaky boards, both WORLD.
- Boards complain under it: on `wood`, a random 1 in 6 of its steps adds `creak_board` at -8 dB (WORLD).
- From the cellar its steps upstairs arrive on `StalkerFeet.floor` (420 Hz): thump, thump across the
  ceiling. From upstairs its steps on cellar concrete arrive the same way, or clearly up the stairwell when
  the player stands in the kitchen.

---

## 4. Doors and objects

Bus `Objects`, `3d`, positioned at the object. Times are seconds from the start of the action.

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
| | 1.70 | `door_latch` | LAYER | - | 0 dB |
| `quick` open (0.35 s) | 0.00 | `door_latch` | LAYER | - | +4 dB, 1.1 |
| | 0.00 | `door_creak_fast` | EVENT | 0.45 | `creak_pitch` |
| `quick` close (0.35 s) | 0.00 | `door_creak_fast` | LAYER | - | -4 dB, `creak_pitch` |
| | 0.30 | `door_slam` | EVENT | 0.55 | - |
| Locked, no key (`door_study`) | 0.00 | `door_locked_rattle` | EVENT | 0.30 | - |
| Unlock with `key_study` (1.0 s) | 0.00 | `door_unlock` | EVENT | 0.15 | - |
| Stalker shoves it (0.3 s) | 0.00 | `door_shove` + `door_creak_fast` (pitch 0.8) | WORLD | 0 | the bang is the location tell |
| Stalker bursts through in `chase` | 0.00 | `door_shove` (+4 dB, 0.9) + `wood_splinter` (-3 dB) | WORLD | 0 | - |

A slow action that is in progress is never cut off; the creak clip may run 0.2 s past the swing.

### 4.2 `door_cellar`

| Moment | Group | Kind | Noise | Notes |
|---|---|---|---|---|
| Player tries it while padlocked | `padlock_rattle` | EVENT | 0.30 | 0.30 is enough to trigger an S1 stir - the door answers |
| S1 stir (8.2) | `stalker_stir`, then `padlock_rattle` at +0.35 s | WORLD | 0 | hasp rattles from the far side |
| S2 breakout (8.3) | `cellar_blow`, `wood_splinter`, `cellar_door_burst`, `padlock_skitter` | WORLD | 0 | cue sheet in 8.3 |

### 4.3 `door_front` (the finale)

| Step | t | Group | Kind | Noise | Notes |
|---|---|---|---|---|---|
| Tapped without `crowbar` / boards gone, no key | 0 | `door_locked_rattle` (pitch 0.8 / 1.0) | EVENT | 0.30 | with `think_boards` / `think_deadbolt` |
| Pry: every hold begin | 0.00 | `board_pry_start` | EVENT | 0.50 | also when resuming a half-pried board |
| | 0.15 | `board_pry_strain` | LAYER | - | pitch 0.90 -> 1.20 with progress; 0.08 s fade out on release or finish |
| Board free (hold reaches 3.0 s) | 0.00 | `board_break_free` | EVENT | 0.90 | house-wide; duck D3 (12.2) |
| | 0.45 | `board_drop` | LAYER | - | the board hits the floor |
| Deadbolt (1.5 s hold) | 0.00 | `deadbolt_turn` | EVENT | 0.20 | fade out 0.08 s if released; a new hold replays it |
| Drag open (2.0 s hold) | 0.00 | `front_door_drag` | EVENT | 0.50 | same release rule |
| Cue `front_door_opened` | - | Rain bus opens (9.5) | - | - | the storm comes in |
| Escape screen +4.0 s | - | `escape_door_creak` | 2D | 0 | the last sound of the game |

### 4.4 Drawers and the cabinet

| Action | Drawers (`drawer_*`) | `cabinet_bathroom` | Kind | Noise |
|---|---|---|---|---|
| `slow` open (1.2 s) | `drawer_slide` | `cabinet_open` | EVENT | 0.06 |
| `slow` close | `drawer_slide`, pitch 0.95 | `cabinet_open`, pitch 0.92 | EVENT | 0.06 |
| `quick` open (0.25 s) | `drawer_yank` | `cabinet_snap` | EVENT | 0.30 |
| `quick` close | `drawer_shut` | `cabinet_snap`, pitch 0.92 | EVENT | 0.30 |

Empty drawers sound exactly like full ones (the brief wants them to cost noise for nothing).

### 4.5 Light switches and bulbs

| Moment | Group | Kind | Noise | Notes |
|---|---|---|---|---|
| Switch tapped | `light_switch` | EVENT | 0.05 | on: pitch 1.0; off: 0.9; a `burst` light's switch still clicks: 0.85 |
| Bulb `on`, idle | `bulb_flicker` at -10 dB every 5-11 s | WORLD | 0 | a lit room can be heard: faint filament buzz |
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
`bank_smash` (EVENT 1.00); +0.45 s `key_drop` at the DropPoint (LAYER). Releasing early is silent.

### 4.7 Hiding spots

| Kind | Enter | Exit | Noise (each) | Peek start (EVENT 0.04) | Peek end (LAYER) | Torn open by it (WORLD) |
|---|---|---|---|---|---|---|
| `closet` | t 0 `closet_door`; t 0.30 `cloth_rustle` +6 dB (LAYER); t 0.55 `closet_door` -3 dB, pitch 0.93 (LAYER) | t 0 `closet_door` pitch 1.04; t 0.42 `closet_door` (LAYER) | 0.15 | `peek_creak` pitch 1.0 | `peek_creak` -6 dB, pitch 0.9 | `wood_splinter` |
| `locker` | t 0 `locker_door`; t 0.42 `locker_door` -2 dB, pitch 0.9 (LAYER) | t 0 `locker_door`; t 0.36 `locker_door` (LAYER) | 0.30 | `peek_creak` pitch 1.3 | same | `hide_tear_metal` |
| `under_bed` | t 0 `under_bed_slide` | t 0 `under_bed_slide` pitch 1.08 | 0.05 | `cloth_rustle` +8 dB | `cloth_rustle` +2 dB | `wood_splinter` pitch 0.75 |

If the flashlight was on when entry starts: `flashlight_click` (LAYER) at t 0. The pistol auto-holsters
without a sound of its own (tech 5.5); the entry sound covers it.

### 4.8 Inspect props

`window_utility`: `window_rattle`, EVENT 0.20. `back_door_utility`: `door_locked_rattle` at pitch 0.8,
EVENT 0.30 (a nailed door tried by hand is a locked-door rattle; it can earn an S1 stir).

---

## 5. Gun

Bus `Gun`. The shot, tail and casings are `3d` (they take the room's reverb: a boom in the cellar, a dead
crack in the study); mechanics are `2d`.

| Moment | t | Group | Kind | Noise | Notes |
|---|---|---|---|---|---|
| Draw (0.4 s) | 0 | `pistol_draw` | EVENT | 0.05 | pitch 1.0 |
| Holster (0.3 s) | 0 | `pistol_draw` | EVENT | 0.05 | pitch 0.88, -3 dB |
| Shot | 0.00 | `pistol_shot` (2 variations) | EVENT | 1.00 | +3 dB clip: the loudest thing in the game, meant to hit the limiter |
| | 0.00 | `pistol_shot_tail` | LAYER | - | the house carrying the shot, 2.5 s |
| | 0.05 | `ear_ring` (2D, `Body`) | LAYER | - | with duck D2 (12.2): for 2.5 s after firing the player hears less |
| | 0.50 | `casing_hard` or `casing_soft` at the feet | EVENT | 0.06 | by surface, below |
| Dry fire | 0 | `pistol_dry` | EVENT | 0.10 | - |
| Reload stage 1: magazine out | 0.00 | `reload_mag_out` | EVENT | 0.25 | the reload's one noise event |
| Reload stage 2: magazine in | 0.90 | `reload_mag_in` | LAYER | - | not played if the reload was cancelled |
| Reload stage 3: slide racked | 1.70 | `reload_slide` | LAYER | - | ready at 2.2 s |

Casing by floor surface: `wood` -> `casing_hard` pitch 0.90; `stairs` -> `casing_hard` 0.95; `concrete`,
`debris` -> `casing_hard` 1.00; `tile` -> `casing_hard` 1.10; `carpet` -> `casing_soft`.

A hit needs no impact clip: the answer is `stalker_stagger` (8.1) within the same frame. A miss is answered
by feet.

---

## 6. Flashlight

Bus `Body`, `2d` (it is in the player's hand).

| Moment | t | Group | Kind | Noise | Notes |
|---|---|---|---|---|---|
| Button: on | 0 | `flashlight_click` | EVENT | 0.04 | pitch 1.0 |
| Button: off | 0 | `flashlight_click` | EVENT | 0.04 | pitch 0.92 |
| Button with an empty battery | 0 | `flashlight_click` | EVENT | 0.04 | click only |
| Low battery (< 20 %): each dropout, every 2-5 s | 0 | `flashlight_stutter` | WORLD | 0 | weak dry tick: "battery" |
| Charge reaches 0 | 0 | `flashlight_die` | EVENT | 0.04 | dying click and fizz |
| Stalker within 7 m, light on | every dip, 0.35-1.1 s | `flashlight_buzz` | WORLD | 0 | harsh buzz, -8 dB at 7 m -> 0 dB at 2 m: "it is near". Must sound nothing like the battery tick |
| Battery swap (hold 0.5 s; 2.0 s) | 0.00 | `flashlight_cap` | EVENT | 0.10 | cap off; the swap's one noise event |
| | 0.55 | `battery_slide` | LAYER | - | old cell out, pitch 0.95 |
| | 1.10 | `battery_slide` | LAYER | - | new cell in, pitch 1.08 |
| | 1.55 | `flashlight_cap` | LAYER | - | cap on, pitch 1.1 |
| | 2.00 | `flashlight_click` | LAYER | - | light returns |
| Entering the `dark_zone` with the light on (0.6 s gutter) | 0.0, 0.2, 0.4 | `flashlight_stutter` | WORLD | 0 | - |
| | 0.60 | `flashlight_die` | EVENT | 0.04 | then `think_dark_zone` |
| Button inside the `dark_zone` | 0, 0.15 | `flashlight_click`, `flashlight_stutter` | EVENT 0.04, WORLD | | click and a feeble glimmer |
| Leaving the `dark_zone` (auto relight) | 0 | `flashlight_click` | LAYER | - | pitch 1.05: the torch flares back |
| Death sequence +0.3 s | - | `flashlight_die` | LAYER | - | - |

---

## 7. Player body

Bus `Body`, `2d`, never muffled by hiding. Player breathing is built from single breath clips retriggered
by code (not loops), so the rate follows the game and a held breath stops it instantly.

### 7.1 Breathing by exertion and fear

| Situation | Group | Rate | Level | Kind / noise |
|---|---|---|---|---|
| `idle`, `walk`, crouched, it is far | none | - | - | silent on purpose: the player is listening |
| `sprint`, stamina below 70 % | `pant_winded` | every second sprint step | -8 dB | LAYER |
| Winded (stamina 0), 4 s | `pant_winded` | once per second, 4 times | 0 dB | EVENT 0.20 each |
| Stamina refilling after a sprint | `pant_winded` | every 0.9 s slowing to 1.6 s | -8 dB fading to silence at 85 % stamina | LAYER |
| Stalker within 6 m, same level, not hiding (not in `dormant`, `stagger`, `retreat`) | `breath_fear` | every 2.6-3.4 s | -8 dB | WORLD, 0 |
| `hiding`, not holding breath | `breath_fear` | every 2.2-2.8 s; 1.6-2.0 s when it is within 4 m | 0 dB | WORLD, 0 (the brief's found meter handles discovery) |
| HOLD BREATH pressed | `breath_hold_in` | once | - | WORLD, 0; then no breath clips at all |
| Holding, breath <= 40 % (2.8 s left) | `breath_pressure` | one 3.0 s riser | 0 dB rising to +10 dB by empty | WORLD, 0; 0.15 s fade if released |
| HOLD BREATH released with breath left | `breath_release` | once | - | WORLD, 0 |
| Breath runs out | `breath_gasp` | once | - | EVENT 0.35; then 2.0 s lockout with `breath_fear` every 1.2 s |
| A chase ends without a kill, player not hiding | `breath_release` | once | -4 dB | WORLD, 0 |

### 7.2 Heartbeat

`heartbeat` is one beat, retriggered every `60 / bpm` s with tech 4.9's formula
(`bpm = lerp(140, 70, clamp((d - 1) / 9, 0, 1))`, d = distance to the stalker).

| Situation | Level | Pitch |
|---|---|---|
| `hiding`, it is 10 m or farther (70 bpm) | -8 dB | 1.00 |
| `hiding`, it is at the spot (140 bpm) | 0 dB (linear in between) | 1.08 |
| while holding breath | +5 dB on top ("heartbeat louder") | - |
| not hiding, it is within 8 m and not `dormant` / `stagger` / `retreat` (P1 extension) | -10 dB, same bpm rule | 1.00 |
| otherwise | off | - |

P2 (brief 9.3): one 30 ms vibration per beat while it is within 6 m.

### 7.3 Fear reactions and death

- `player_startle` (P2): one involuntary gasp, cooldown 10 s, never while hiding - on the first S1 stir of
  a run, on cue `s2_burst`, on a bulb bursting within 5 m, and 0.2 s after it enters `chase`. Noise 0.
- Death (from `player_died`, t = 0): `stalker_shriek` at its head (+3 dB) -> 0.30 s `flashlight_die` ->
  0.55 s `death_crack` -> **0.90 s everything stops** (`stop_all`, no fade) -> 2.0 s of total silence, UI
  included -> 2.90 s `death_drone` fades in over 1.5 s under the death line -> buttons 1.5 s later. If the
  player was hidden, the spot's tear-open sound (4.7) plays first.

---

## 8. Stalker

All WORLD, noise 0. Vocals on `StalkerVoice` (inside `World`), except `stalker_breath_close` on `StalkerClose`.

### 8.1 Sounds per state

| State | Feet (3.2) | Voice and breath | Body and world | Tension (10) |
|---|---|---|---|---|
| `dormant` | none | `stalker_breath_close` loop fixed 0.4 m inside `door_cellar` (stairs side, 0.3 m up), -6 dB: slow wet breathing within about 2 m of the door, dulled by it | S1 stirs (8.2) | off |
| `breakout` | none until 7.0 s | first sound at 7.0 s: `stalker_inhale` +4 dB, pitch 0.85 | blows, burst, padlock, bulbs (8.3) | off |
| `patrol` | slow, heavy | `stalker_click` every 4-8 s (3-6 s at menace 3), random | `creak_board` under it; `door_shove` on closed doors; bulbs die near it | off |
| `listen` | **stop** | t 0.3 s `stalker_inhale` (long sniff) | t 0 `stalker_joint` (head turns) | off |
| `investigate` | brisk | `stalker_breath_rattle` loop on it, -2 dB (0 dB at alert or chase speed); no clicks | doors, bulbs | level 1 |
| `search` | prowling | `stalker_breath_rattle` -4 dB; `stalker_hiss` every 5-9 s | `stalker_hand_drag` on half of its moves; `stalker_joint` on 40 % of its stops | level 1 |
| `inspect` | stop; one weight shift | rattle loop out (0.8 s); `stalker_breath_close` loop on its head, 0 dB, 0.6 s in, 0.8 s out | t 0 `stalker_joint` | silence if it is the player's spot |
| `chase` | pounding | entry: `stalker_shriek` + `sting_spotted`; then `stalker_snarl` every 1.6-2.6 s; breath loops off | `door_shove` + `wood_splinter` through doors | level 2 |
| chase lost -> `search` | - | `stalker_hiss` at once | - | level 1 |
| `attack` | - | `stalker_attack` at the start of the 0.6 s grab | tear-open sound if the player is hidden | level 2 |
| `stagger` | stumbling | `stalker_stagger` once (2.5 s), pitch 1.00 / 0.96 / 0.92 / 0.88 for hit 1 / 2 / 3 / 4+ ("it comes back worse") | - | cut in 0.4 s |
| `retreat` | fast, fading | `stalker_retreat` once, following it; then nothing while it waits | doors | off |
| back to `patrol` after `retreat` | - | one `stalker_click`: it is coming back | - | off |

Only one breath loop plays at a time. All its one-shots use `play_on(self)` so they move with it.

### 8.2 S1 - it stirs (menace 0)

Trigger: any player noise of loudness 0.30 or more (cooldown 10 s), and once, forced, 0.6 s after
`note_01` is closed. t 0: `stalker_stir` (random of thump / drag / groan), positioned 1.6 m below the
`door_cellar` doorway on the stairs side - it is on the cellar level behind a locked door, so it arrives on
the `.floor` twin as a blow from under the kitchen. t 0.35: `padlock_rattle` at the hasp, -4 dB (WORLD).
First stir of a run also fires `player_startle`.

### 8.3 S2 - breakout cue sheet (t = seconds after `bank_smash`)

| t | Cue | Sound | Where | Level |
|---|---|---|---|---|
| 0.0 | `s2_started` | `bank_smash` (EVENT 1.00) | the bank | - |
| 0.0-0.3 | | `Ambience` bus to -50 dB; every `SfxEmitter3D` stops with a 0.3 s fade; tension off; house settling and thunder held | - | - |
| 0.45 | | `key_drop` | DropPoint | - |
| 0.0-2.5 | | **deliberate silence**: only what the player does is audible | - | - |
| 2.5 | `s2_blow_1` | `cellar_blow` | `door_cellar` | 0 dB |
| 4.0 | `s2_blow_2` | `cellar_blow` + `wood_splinter` | `door_cellar` | +2 dB, pitch 0.94 |
| 5.5 | `s2_burst` | `cellar_door_burst`; `player_startle`; `light_kitchen` starts flickering (`bulb_flicker`) | door / bulb | - |
| 5.75 | | `padlock_skitter` | 2 m into the kitchen | - |
| 6.5 | `s2_light_burst` | `bulb_burst` | `light_kitchen` | - |
| 7.0 | `s2_emerged` | `stalker_inhale` (+4 dB, pitch 0.85) | its head, in the doorway | - |
| 7.0-11.0 | | `Ambience` returns over 4.0 s; emitters restart with a 4.0 s fade in; `tension_low` in (investigate) | - | - |
| 7.0 on | | `stalker_step_debris` across the splinters, then tile, then wood down the hallway; `stalker_breath_rattle` | on it | - |
| ~10-11 | | `light_hallway`: `bulb_flicker` for 1.5 s, `bulb_burst` | bulb | - |
| >= 12 | | `door_shove` on `door_child_bedroom` if closed; search sounds; the hide (7.1, 7.2) | - | - |

### 8.4 S6 - nest return

`pickup_crowbar` (EVENT 0.25) -> cue `s6_started`: `tension_swell`; its footsteps overhead turn and come
(heard on `.floor`). Cue `s6_stair_pause`: for 3 s it makes **no sound at all** - no steps, no breath loop,
no clicks - and `tension_low` fades to silence in 0.5 s. Then the descent: `stalker_step_stairs` every
0.45 m at +2 dB with `creak_tread` on treads 3, 6 and 10; `tension_low` returns. In the cellar:
`stalker_step_concrete`, rattle loop, the 12 s search with hisses and hand drags. In the dark its feet and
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
| `bathroom` | upstairs | -20 | - | -22 | tap drip, pipes knocking |
| `child_bedroom` | upstairs, dead | -30 | - | -34 | near silence |
| `master_bedroom` | upstairs | -20 | - | -18 | a loose shutter knocking outside |
| `study` | upstairs, dead | -24 | - | absent | dead quiet, thick: no rain, no emitters, almost no reverb |
| `cellar_stairs` | transition | -26 | -22 | -36 | the rain falls away tread by tread |
| `cellar` | cellar | - | -14 | absent | furnace hiss and tick, slow drip, the house heard through the floor |

Layers crossfade over 1.5 s on `Level.player_room_changed`.

### 9.2 Positioned emitters (`SfxEmitter3D`, bus `Emitters`, occluded and reverberated like any voice)

| Node name | Room | Where | Group | Mode | Interval (s) | `volume_db` |
|---|---|---|---|---|---|---|
| `emit_utility_rain_window` | `utility_room` | on the glass of `window_utility`, 1.4 m up | `amb_rain_window` | loop | - | 0 |
| `emit_utility_heater` | `utility_room` | water heater tank, 1.0 m up | `metal_tick` | interval | 3-9 | 0 |
| `emit_kitchen_fridge` | `kitchen` | fridge, 1.0 m up | `amb_fridge_hum` | loop | - | 0 |
| `emit_kitchen_fridge_shudder` | `kitchen` | fridge | `fridge_shudder` | interval | 50-110 | 0 |
| `emit_kitchen_tap` | `kitchen` | sink tap | `tap_drip` | interval | 2.5-6 | 0 |
| `emit_living_chimney` | `living_room` | fireplace opening, 0.8 m up | `amb_wind_chimney` | loop | - | 0 |
| `emit_foyer_door_wind` | `foyer` | on the boards of `door_front`, 1.2 m up | `wind_boards` | interval | 5-12 | 0 |
| `emit_hallway_settle_a` | `hallway` | ceiling, one third of the way from the kitchen end | `house_settle` | interval | 14-32 | -4 |
| `emit_hallway_settle_b` | `hallway` | ceiling, two thirds of the way | `house_settle` | interval | 14-32 | -4 |
| `emit_bathroom_tap` | `bathroom` | basin tap | `tap_drip` | interval | 1.8-4 | +2 |
| `emit_bathroom_pipes` | `bathroom` | wall behind the basin, 1.5 m up, 0.2 m inside the room | `pipes_knock` | interval | 14-40 | 0 |
| `emit_master_shutter` | `master_bedroom` | outside wall at the window, 1.5 m up, 0.2 m inside the room | `shutter_knock` | interval | 2-9 | 0 |
| `emit_cellar_furnace` | `cellar` | furnace mouth, 0.6 m up | `amb_furnace_hiss` | loop | - | 0 |
| `emit_cellar_furnace_tick` | `cellar` | furnace body, 1.0 m up | `metal_tick` | interval | 1.5-5 | +2 |
| `emit_cellar_drip` | `cellar` | 1.5 m from `stair_foot_point`, on the floor | `cellar_drip` | interval | 3-7 | 0 |

`child_bedroom`, `study` and `cellar_stairs` have no emitters, by design. The furnace pair is the audio
beacon for the tool wall (`max_distance` 16 m: audible from the stair foot); the drip marks the way back
to the stairs. Lit ceiling bulbs buzz (4.5). There is no clock: the brief gives every room its voice
already, and a regular tick would mask the footsteps the player lives by.

All emitters are in the node group `sfx_emitters` so the S2 silence can stop and restart them (8.3).

### 9.3 Random one-shots: the house settling

Group `house_settle` (3 variations: a slow timber creak, a dull distant thump, a dry beam tick), 3D on `Emitters`.

| Rule | Value |
|---|---|
| Interval | random 18-45 s; the first not before 20 s of run time |
| Position | a random point of a room adjacent to the player's, 2.4 m above its floor (cellar: 2.0 m) |
| Level | -3 to +3 dB random on the clip's -10 dB |
| Only while | tension level 0, game state `playing` |
| Never | between `s2_started` and `s2_emerged`; during the 25 s after `first_search_ended` (S4: true quiet); while the player hides; while player and stalker are both on the cellar level; within 6 m of the stalker (its position must stay honest) |

These are timber sounds, never footsteps, breaths or doors: the player may wonder "was that it?" but its
real sounds stay unmistakable.

### 9.4 Thunder (P1)

`thunder_roll` (2 variations, 4.0 s each, 2D on `Ambience`, -6 dB with +/-2 dB random): every 45-80 s
while `playing`, 0.3 s after cue `thunder_incoming`; the 4 s roll is the brief's hearing mask. Never
during S2, never in the 25 s of S4, never while both are on the cellar level. No ducking: thunder is
allowed to cover things - that is the opening it gives the player.

### 9.5 Game states and the rain filter

| State / moment | Audio |
|---|---|
| `title` | beds and emitters of the room the title camera stands in (`foyer`: rain, wind gusts through the boards); no tension; UI sounds |
| `reading` | beds continue at -6 dB (duck D6); the world's one-shots and emitters pause with the tree; paper sounds on `UI` |
| `paused` | everything paused except `UI` |
| Cue `front_door_opened` | `Rain` filter 1800 -> 7000 Hz and `Rain` bus +6 dB over 1.0 s |
| `escaped` (t = 0) | world voices and tension fade out over 0.5 s; `Rain` filter -> 20500 Hz, `amb_rain` layer -> 0 dB over 0.5 s (rain full and open); 4.0 s of rain alone; then `escape_door_creak`; rain continues until the player leaves the screen |
| `dead` | 7.3 |
| Restart / title | `Rain` filter back to 1800 Hz, bus offsets cleared, all ducks released |

---

## 10. Tension layer (drones and textures only - never music) and silence

Two looping sound-effect drones and two one-shot textures, all 2D on `Tension`. No pitch material, no
rhythm beyond a slow throb, no instruments.

| Layer | Group | What it is |
|---|---|---|
| L1 | `tension_low` | low dark drone with a slow pulsing throb - "it is looking" |
| L2 | `tension_high` | harsh grinding metallic drone - "it has you" |
| T1 | `sting_spotted` | one violent metallic stab the instant a chase starts (with its shriek) |
| T2 | `tension_swell` (P2) | one slow rising scrape: at cue `s6_started`, and when a search begins in the room where the player is hiding; cooldown 20 s |

Target level of each loop by stalker state (dB on the layer; "off" = faded out and stopped):

| Stalker state | L1 `tension_low` | L2 `tension_high` |
|---|---|---|
| `dormant`, `breakout`, `patrol` (including `listen`), `retreat` | off | off |
| `investigate` | -16 | off |
| `search` | -12 | off |
| `inspect` of the **player's own** spot | off (out over 0.6 s) | off |
| `inspect` of another spot | -12 | off |
| `chase` | -14 (kept underneath) | -5 |
| `attack` | -14 | -3 |
| `stagger` | off | off |

L1 also gains +0 dB when it is 12 m or farther, rising linearly to +4 dB at 3 m.

| Change | Fade |
|---|---|
| level 0 -> 1 | L1 in over 2.0 s |
| level 1 -> 2 | L2 in over 0.25 s; L1 to -14 dB over 0.25 s |
| level 2 -> 1 (trail lost) | L2 out over 2.5 s; L1 to its target over 2.5 s |
| level 1 -> 0 (it gives up) | L1 out over 5.0 s - its footsteps recede into nothing |
| any -> `stagger` | both out in 0.4 s: the shot kills the dread dead |
| `inspect` of the player's spot ends without a find | L1 back to -12 dB over 1.5 s |
| death | cut at 0.9 s with everything else |

Nothing non-diegetic plays while it is unaware, however close it is: then there are only its feet, its
throat, the flashlight buzz and the player's own breath and heart.

**Where silence is used on purpose**

| # | Moment | What is removed |
|---|---|---|
| 1 | S2, 0.0-2.5 s after the smash | all ambience (-50 dB), all emitters, tension, settling, thunder |
| 2 | It inspects the player's hiding spot | tension; while breath is held also the player's breathing and 6 dB of ambience. What is left: heartbeat, its breath at the slats |
| 3 | S4, 25 s after the first search | settling, thunder, tension: the deepest relief in the level |
| 4 | `study` | rain, emitters, nearly all reverb |
| 5 | `child_bedroom` | beds at -30 / -34 dB, no emitters |
| 6 | S6, 3 s at the top of the stairs | every stalker sound and the tension layer |
| 7 | `cellar` | rain, wind, thunder, settling: only furnace, drip and what comes through the ceiling |
| 8 | After each gunshot | 12 dB of ambience and 6 dB of the player's own steps for 2.5 s, under the ear ring |
| 9 | Death, 0.9-2.9 s | everything, UI included |
| 10 | Escape, first 4 s | everything but open rain |
| 11 | Calm exploration | the player does not breathe audibly and no drone plays: the house is quiet enough to hear a tap drip two rooms away |

---

## 11. UI sounds

2D on `UI` (-6 dB), the only bus that plays while the tree is paused. Dry, small, wooden and papery -
nothing electronic.

| Moment | Group | Level / pitch |
|---|---|---|
| Any menu button (Options, Resume, Restart, Quit to title, Title, toggles) | `ui_tap` | 0 dB, 1.0 |
| Begin, Try again, Play again | `ui_confirm` (P2; fallback `ui_tap` +3 dB, pitch 0.7) | - |
| PAUSE pressed (pause screen opens) | `ui_tap` | pitch 0.8 |
| Options slider, each 10 % step | `ui_tap` | -8 dB, pitch 1.3 |
| Note picked up (overlay opens) | `note_pickup` | EVENT 0.03 in the world |
| Note overlay closed | `ui_note_close` | - |
| Pickup refused (carry limit) | `ui_tap` | pitch 0.7 |
| Inventory: an item is added (battery count, key icons, ammo count) | the pickup's own world sound (4.6) | no extra HUD sound |
| Objective, thought and tutorial lines; hold ring; noise ring | none, on purpose | text must never mask the house |
| In-game touch buttons (crouch, sprint, flashlight...) | none | their world sound is the feedback |

---

## 12. Mix

### 12.1 Relative levels

Reference: the player's walking footstep on wood (clip -13 dB) heard in the room. Everything is placed
around it with clip `volume_db` (files are peak-normalised, Appendix C); bus faders stay at the defaults of
section 1 unless the owner retunes.

| Family | Clip dB | Against the reference |
|---|---|---|
| Gunshot; bank smash; cellar blows and burst | +3; +2; +3 / +4 | the ceiling: +15 dB and more; they hit the limiter |
| Board comes free; its shriek, stagger scream | +1; +2 | +14 dB |
| Door slam, door shoved, tear-open, bulb burst | -3 to -1 | +10 dB |
| Pry start, door dragged, quick door, debris step, gasp | -7 to -4 | +6 to +9 dB |
| Stalker footsteps (at the source) | -8 to -3, bus +2 | +7 to +12 dB at the source; they must survive 15 m and a wall |
| Rattles, quick drawers, locker, creaky board / tread, crowbar, reload | -10 to -7 | +3 to +6 dB |
| Player footsteps, walking | -18 (carpet) to -10 (stairs) | reference |
| Stalker vocals: click, hiss, inhale, snarl | -8 to -3 | above the player's feet, below a slam |
| Unlock, closet, slow door, dry fire, battery swap | -17 to -12 | 0 to -4 dB |
| Slow drawers, switch, pickups, peek, casing, flashlight click, cloth | -22 to -17 | -5 to -9 dB: felt as much as heard |
| Player breath, heartbeat | -14, -8 (state offsets in 7) | close and dry, always intelligible while hiding |
| Emitter one-shots (drips, ticks, knocks) | -14 to -8 | -1 to +5 dB at 1 m, gone by 7-12 m |
| Room beds | -10 (rain at the utility window) to -34 | a floor, never a wash |
| Tension loops | -16 to -3 by state | under the diegetic sound except in a chase |
| UI | -6 to -2, bus -6 | modest |

### 12.2 Ducking rules

A duck is a temporary offset added to a bus volume by the audio director; offsets add up, the result is
clamped at -60 dB, fades are linear in dB.

| # | When | Bus | Offset | Attack | Held | Release |
|---|---|---|---|---|---|---|
| D1 | cue `s2_started` | `Ambience` (and all emitters stop) | -50 dB | 0.3 s | until `s2_emerged` | 4.0 s |
| D2 | every `pistol_shot` | `Ambience` / `Footsteps` | -12 / -6 dB | 0.05 s | 0.4 s | 2.5 s |
| D3 | `bank_smash`, `board_break_free` | `Ambience` | -8 dB | 0.05 s | 0.5 s | 1.5 s |
| D4 | tension level 2 (`chase`, `attack`) | `Ambience` | -6 dB | 0.5 s | while level 2 | 3.0 s |
| D5 | hiding and holding breath | `Ambience` | -6 dB | 0.3 s | while held | 0.8 s |
| D6 | game state `reading` | `Ambience` | -6 dB | 0.3 s | while reading | 0.5 s |
| D7 | death, 0.9 s after `player_died` | all voices stopped, 2.0 s | - | none | 2.0 s | then the death drone only |
| - | always | `World` compressor (threshold -10 dB, 3:1) | - | 5 ms | - | 200 ms: a slam or shot briefly pushes the room down by itself |

Never ducked: `StalkerFeet`, `StalkerVoice`, `StalkerClose`. The player must never lose it because of the mix.

### 12.3 `noise_loudness` by sound family (copied from brief 6.3; the manifest carries exactly these)

| Brief 6.3 row | Group(s) | `noise_loudness` | Clip dB |
|---|---|---|---|
| Pistol shot | `pistol_shot` | 1.00 | +3 |
| `piggy_bank` smash | `bank_smash` | 1.00 | +2 |
| Board comes free | `board_break_free` | 0.90 | +1 |
| Door `quick` close (slam) | `door_slam` | 0.55 | -3 |
| Board pry begins; `door_front` dragged open | `board_pry_start`; `front_door_drag` | 0.50 | -4 |
| Door `quick` open | `door_creak_fast` | 0.45 | -5 |
| Footstep `debris` (walk) | `footstep_debris` | 0.36 | -7 |
| Gasp when breath runs out | `breath_gasp` | 0.35 | -7 |
| `creaky_tread` (walk; 0.10 crouch, 0.50 sprint) | `creak_tread` | 0.32 | -7 |
| `creaky_board` (walk; 0.08 crouch, 0.45 sprint) | `creak_board` | 0.30 | -8 |
| Locked door rattle | `door_locked_rattle`, `padlock_rattle` | 0.30 | -8 |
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
| (not in the brief) turn scuff | `foot_scuff` | 0.02 | -20 |
| Stalker, house, ambience, tension, UI, every LAYER-only group | all other groups | 0 | - |

Footstep rows are the `walk` values; sprint is x 2.4 and crouch x 0.3 in code (3.1).

---

## 13. Clip count, credits, what to cut first

Estimate rule: automatic duration = 50 credits; set duration = 10 credits per second.

| Category | Clips | P0 | P1 | P2 | Loops | Auto-duration | Credits P0 | P1 | P2 | Total |
|---|---|---|---|---|---|---|---|---|---|---|
| `footsteps` | 20 | 15 | 5 | 0 | 0 | 0 | 92 | 35 | 0 | 127 |
| `stalker_steps` | 11 | 7 | 4 | 0 | 0 | 0 | 46 | 26 | 0 | 72 |
| `doors` | 21 | 15 | 5 | 1 | 0 | 6 | 399 | 120 | 10 | 529 |
| `objects` | 22 | 16 | 6 | 0 | 0 | 4 | 211 | 126 | 0 | 337 |
| `gun` | 11 | 5 | 5 | 1 | 0 | 2 | 74 | 92 | 30 | 196 |
| `flashlight` | 6 | 4 | 2 | 0 | 0 | 0 | 25 | 10 | 0 | 35 |
| `body` | 12 | 5 | 6 | 1 | 0 | 0 | 50 | 100 | 6 | 156 |
| `stalker` | 19 | 8 | 9 | 2 | 2 | 3 | 328 | 186 | 16 | 530 |
| `ambience` | 20 | 5 | 11 | 4 | 7 | 0 | 550 | 438 | 80 | 1068 |
| `tension` | 5 | 3 | 1 | 1 | 3 | 0 | 390 | 20 | 40 | 450 |
| `ui` | 3 | 1 | 1 | 1 | 0 | 0 | 5 | 8 | 6 | 19 |
| **Total** | **150** | **84** | **55** | **11** | **12** | **15** | **2170** | **1161** | **188** | **3519** |

- **150 clips** (the cap), 119 groups, **12 loops** (the cap) totalling 137 s, none longer than 15 s.
- **P0 + P1 = 3,331 credits** (limit 4,500): 1,169 credits are left for re-rolls of clips that come out
  wrong - spend them on P0 first. With P2: 3,519.
- Short set durations (0.5-1.0 s) on steps, clicks and ticks are what make this fit; the 15
  automatic-duration clips are the ones whose natural tail matters (shot, smash, slam, shriek, bursts).

**Cut order** (each step keeps the game complete; the fallback is what plays instead):

| Order | Cut | Saves | Fallback |
|---|---|---|---|
| 1 | P2 (6 clips): `ear_ring`, `tension_swell`, `player_startle`, `fridge_shudder`, `board_drop`, `stalker_joint` | 114 | nothing plays (leave the hook empty); duck D2 stays |
| 2 | P2 variations (4 clips): `thunder_roll_02`, `house_settle_03`, `metal_tick_02`, `stalker_click_03` | 68 | the group's other clips |
| 3 | P2 (1 clip): `ui_confirm` | 6 | `ui_tap` +3 dB, pitch 0.7 |
| 4 | Thunder altogether (`thunder_roll_01`) - the brief marks the thunder mask P1 | 40 | no thunder, no mask |
| 5 | P1 variations of sounds that keep a P0 clip (20 clips): `footstep_wood_03`, `footstep_tile_03`, `creak_board_02`, `creak_tread_02`, the four P1 `stalker_step_*` clips, `door_creak_slow_02`, `board_break_free_02`, `pistol_shot_02`, `pant_winded_02`, `breath_fear_02`, `breath_fear_03`, `stalker_stir_02`, `stalker_stir_03`, `stalker_click_02`, `stalker_inhale_02`, `stalker_shriek_02`, `house_settle_02` | 358 | `pitch_random` carries the variety |
| 6 | P1 texture (9 clips): `amb_wind_chimney`, `amb_rain_window`, `wind_boards`, `shutter_knock`, `pipes_knock`, `cellar_drip`, `tap_drip`, `metal_tick_01`, `house_settle_01` | 383 | rooms keep their bed only; raise `amb_rain` 4 dB in `utility_room` and `foyer` |
| 7 | P1 layers (25 clips): `door_latch`, `padlock_skitter`, `board_pry_strain`, `key_drop`, `battery_slide`, `flashlight_stutter`, `reload_mag_in`, `reload_slide`, `casing_soft`, `pistol_shot_tail`, `breath_hold_in`, `breath_release`, `breath_pressure`, `bulb_flicker`, `pickup_ammo`, `pickup_pistol`, `wood_splinter`, `hide_tear_metal`, `stalker_hand_drag`, `stalker_snarl`, `stalker_attack`, `stalker_retreat`, `sting_spotted`, `ui_note_close`, `foot_scuff` | 380 | the EVENT each one decorates still plays; `pickup_battery` stands in for other pickups; `casing_hard` -6 dB for carpet; `stalker_shriek` covers attack and retreat; `note_pickup` for closing; no turn scuff |
| never | the 84 P0 clips (2,170 credits) | - | every row of brief 6.3, six surfaces for both walkers, both stalker breath loops, both tension loops, the death drone and the beds |

---

## Appendix A - hook map (default value of every `sfx_*` / `sfxp_*` property)

Owner packages as in tech 4.12. Property names are suggestions except those tech.md already fixes
(`sfxp_footstep`, `sfx_creak_board`, `sfx_creak_tread`, `sfx_gasp`, `sfx_shot`, `sfx_open_quick`,
`sfx_open_slow`, `sfx_close_quick`, `sfx_close_slow`, `sfx_locked`, `sfx_unlock`, `sfx_shoved`,
`sfx_smash`, `sfx_inspect`, `sfx_group`). Every manifest group appears here at least once.

| Package / component | Hook = group |
|---|---|
| player / footsteps | `sfxp_footstep` = `footstep_`; `sfx_creak_board` = `creak_board`; `sfx_creak_tread` = `creak_tread`; `sfx_scuff` = `foot_scuff`; `sfx_cloth` = `cloth_rustle` |
| player / movement, breath | `sfx_pant` = `pant_winded`; `sfx_breath` = `breath_fear`; `sfx_hold_in` = `breath_hold_in`; `sfx_release` = `breath_release`; `sfx_gasp` = `breath_gasp`; `sfx_pressure` = `breath_pressure`; `sfx_startle` = `player_startle` |
| player / flashlight | `sfx_click` = `flashlight_click`; `sfx_die` = `flashlight_die`; `sfx_stutter` = `flashlight_stutter`; `sfx_buzz` = `flashlight_buzz`; `sfx_cap` = `flashlight_cap`; `sfx_battery` = `battery_slide` |
| gun | `sfx_shot` = `pistol_shot`; `sfx_shot_tail` = `pistol_shot_tail`; `sfx_ear_ring` = `ear_ring`; `sfx_dry` = `pistol_dry`; `sfx_reload_out` = `reload_mag_out`; `sfx_reload_in` = `reload_mag_in`; `sfx_reload_slide` = `reload_slide`; `sfx_casing_hard` = `casing_hard`; `sfx_casing_soft` = `casing_soft`; `sfx_draw` = `pistol_draw` |
| interactables / door | `sfx_open_slow` = `door_creak_slow`; `sfx_close_slow` = `door_creak_slow`; `sfx_open_quick` = `door_creak_fast`; `sfx_close_quick` = `door_slam`; `sfx_latch` = `door_latch`; `sfx_swing_fast` = `door_creak_fast`; `sfx_locked` = `door_locked_rattle`; `sfx_unlock` = `door_unlock`; `sfx_shoved` = `door_shove`; `sfx_splinter` = `wood_splinter` |
| interactables / cellar door | `sfx_locked` = `padlock_rattle`; `sfx_blow` = `cellar_blow`; `sfx_splinter` = `wood_splinter`; `sfx_burst` = `cellar_door_burst`; `sfx_padlock_skitter` = `padlock_skitter` (whichever of stalker / cellar door plays the blows per tech 4.12 owns `sfx_blow`) |
| interactables / front door | `sfx_locked` = `door_locked_rattle`; `sfx_pry_start` = `board_pry_start`; `sfx_pry_strain` = `board_pry_strain`; `sfx_board_free` = `board_break_free`; `sfx_board_drop` = `board_drop`; `sfx_deadbolt` = `deadbolt_turn`; `sfx_drag` = `front_door_drag` |
| interactables / drawer | `sfx_open_slow` = `sfx_close_slow` = `drawer_slide`; `sfx_open_quick` = `drawer_yank`; `sfx_close_quick` = `drawer_shut` |
| interactables / cabinet | `sfx_open_slow` = `sfx_close_slow` = `cabinet_open`; `sfx_open_quick` = `sfx_close_quick` = `cabinet_snap` |
| interactables / light | `sfx_switch` = `light_switch`; `sfx_flicker` = `bulb_flicker`; `sfx_burst` = `bulb_burst` |
| interactables / pickup | `sfx_pickup` = `pickup_battery` / `pickup_ammo` / `pickup_pistol` / `pickup_key` / `pickup_crowbar` per scene; note: `sfx_pickup` = `note_pickup`; `sfx_refused` = `ui_tap` |
| interactables / breakable | `sfx_windup` = `cloth_rustle`; `sfx_smash` = `bank_smash`; `sfx_drop` = `key_drop` |
| interactables / hiding spot | closet: `sfx_door` = `closet_door`, `sfx_peek` = `peek_creak`, `sfx_tear` = `wood_splinter`; locker: `locker_door`, `peek_creak`, `hide_tear_metal`; under_bed: `under_bed_slide`, `cloth_rustle`, `wood_splinter`; all: `sfx_cloth` = `cloth_rustle` |
| interactables / inspect | `window_utility`: `sfx_inspect` = `window_rattle`; `back_door_utility`: `sfx_inspect` = `door_locked_rattle` |
| stalker / audio | `sfxp_footstep` = `stalker_step_`; `sfx_creak_board` = `creak_board`; `sfx_creak_tread` = `creak_tread`; `sfx_breath_move` = `stalker_breath_rattle`; `sfx_breath_close` = `stalker_breath_close`; `sfx_stir` = `stalker_stir`; `sfx_hasp` = `padlock_rattle`; `sfx_click` = `stalker_click`; `sfx_inhale` = `stalker_inhale`; `sfx_hiss` = `stalker_hiss`; `sfx_hand_drag` = `stalker_hand_drag`; `sfx_joint` = `stalker_joint`; `sfx_shriek` = `stalker_shriek`; `sfx_snarl` = `stalker_snarl`; `sfx_attack` = `stalker_attack`; `sfx_stagger` = `stalker_stagger`; `sfx_retreat` = `stalker_retreat`; `sfx_death_crack` = `death_crack` |
| audio_runtime / director | `tension_groups` = `tension_low`, `tension_high`; `sfx_sting` = `sting_spotted`; `sfx_swell` = `tension_swell`; `sfx_death_drone` = `death_drone`; `sfx_heartbeat` = `heartbeat`; `sfx_settle` = `house_settle`; `sfx_thunder` = `thunder_roll`; `sfx_escape_creak` = `escape_door_creak`; room layers `amb_rain`, `amb_roomtone_house`, `amb_roomtone_cellar` |
| level / emitters (`sfx_group`) | `amb_rain_window`, `amb_fridge_hum`, `amb_wind_chimney`, `amb_furnace_hiss`, `fridge_shudder`, `tap_drip`, `metal_tick`, `pipes_knock`, `shutter_knock`, `cellar_drip`, `wind_boards`, `house_settle` (9.2) |
| visuals_ui | `sfx_tap` = `ui_tap`; `sfx_confirm` = `ui_confirm`; `sfx_note_close` = `ui_note_close` |

---

## Appendix B - where this file asks for more than tech.md's mechanisms state

These are audio behaviour rules (this document's ground). Each is small; none changes an API.

1. Occlusion runs in twin mode; twin filters need a slope and resonance (section 1).
2. The S2 duck also stops every `SfxEmitter3D` (group `sfx_emitters`) and restarts them on `s2_emerged`;
   a bus duck alone would let their reverb sends through (8.3).
3. Tension: L1 stays under L2 during a chase; both go silent while it inspects the player's own spot; L1
   has a distance trim; stingers T1 / T2 (10).
4. `heartbeat` plays on `Body`, not on the tension bus, and (P1) also outside hiding within 8 m (7.2).
5. Hiding cutoff per spot kind, with 1400 Hz as the single-value fallback (2.3).
6. The `Rain` bus filter is moved by code on `front_door_opened`, `escaped` and restart (9.5).
7. The stalker steps every 0.45 m on the stair ramp (3.2). Its sounds stop completely during `s6_stair_pause`.
8. Player stride accumulator never resets; first step after a standstill lands at half a stride (3.1).
9. Player breathing is retriggered one-shots (`breath_fear`), not a loop (7.1). The stalker's two breaths are loops.
10. Ducks D2-D6 (12.2). `reading` keeps the beds playing (tech 4.8) at -6 dB.
11. `note_pickup` is a 2D clip on `UI` played with `play_noise` just before `Game.open_note` (4.6).
12. A `burst` light's switch still clicks with its 0.05 noise (4.5).
13. No house settling or thunder while player and stalker are both on the cellar level, or during S4 (9.3, 9.4).
14. Noise beyond the brief's rows (ground rule 2): `foot_scuff` 0.02; `door_locked_rattle` 0.30 when the
    player tries `door_front` by hand or `back_door_utility`. Game Director's call if these should be 0.

---

## Appendix C - delivery spec for the sound pipeline

- Model `eleven_text_to_sound_v3` only, with the manifest's `prompt`, `duration_seconds` (omit when null),
  `prompt_influence` and `loop`. **Never a music model.** If a drone comes back tonal or rhythmic like a
  song, re-roll it.
- One-shots: mono, 44.1 kHz, 16-bit WAV. Trim leading silence to 2 ms or less (a footstep must start on
  its transient), trim the tail at -60 dB with a 20 ms fade, high-pass at 30 Hz, peak-normalise to -3 dBFS.
- Loops: OGG Vorbis, 44.1 kHz, quality 5; mono when `spatial` is `3d`, stereo allowed when `2d`. No fades
  (the model's loop flag makes the seam); check the seam by ear. Normalise to -20 dBFS RMS with peaks under -6 dBFS.
- Path = the manifest's `file`. A clip that fails generation is left out: `Sfx` tolerates missing files,
  and the audit (tech 4.13) will list it.
- Re-roll checklist: single-footstep clips contain exactly one step; no clip contains a voice or a word;
  stalker steps are heavier and wetter than any player step; `flashlight_stutter` and `flashlight_buzz` are
  clearly different sounds; `tap_drip` and `cellar_drip` are single drops.
