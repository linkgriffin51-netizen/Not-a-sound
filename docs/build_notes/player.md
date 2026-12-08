# Build notes: player

Built, then independently verified and repaired. Specs in docs/specs stay the source of truth.

## What others rely on

- `scenes/player/player.tscn`, root `Player` (class `Player extends PlayerBase`), layer 4, mask 11, group
  `player`. Node paths as tech.md 5.1: `Head` (pitch, bob, shake, recoil), `Head/Camera` (current; cull
  mask excludes layer 15), `Head/Camera/Glow`, `Head/Camera/Viewmodel/TorchHand/{Meshes, Flashlight,
  HandFill, BeamDust}`, `Head/Camera/Viewmodel/WeaponMount` (empty: seam 1 instances the pistol here),
  components `Movement`, `Footsteps`, `Interaction`, `Hiding`, `Breath`, `Death`.
- Everything other packages need is on `PlayerBase`. `add_recoil` goes to `PlayerHead`; `add_shake` is a
  roll kick (largest wins); the player shakes itself on `s2_blow_1`, `s2_blow_2`, `s2_burst`.
- `is_hiding()` is true from the start of the entry move to the end of the exit move; `hiding_entered` /
  `hiding_exited` fire when those moves finish. `get_eye_position()` follows the crouch / hiding eye height.
- `PFLAG_FLASHLIGHT_ON` is the shining formula of tech 5.3: it goes false at once on an empty battery or
  on entering a dark zone; the 0.6 s gutter after it is look and sound only.
- A `dark_zone` HazardZone calls `set_in_dark_zone`; the flashlight reacts to `dark_zone_changed`.
- `Player.silence()` (called at `DEATH_CUT_S` and on `Game.player_escaped`) stops every player sound.
- Settings: the glow follows `Settings.changed(&"brightness")`; `look_sensitivity` is read every frame.
- Sounds: EVENTs through `Sfx.play_noise` with brief 6.3 loudness (footstep_<surface>, creak_board /
  creak_tread, foot_scuff, cloth_rustle, pant_winded, breath_gasp, flashlight_click / die / cap); 2D
  layers through `Sfx.play` (breath_fear, breath_hold_in / release / pressure, player_startle,
  flashlight_stutter / buzz, battery_slide, ui_tap, pant_winded layers).

## Deviations from the spec

- On hide entry the player plays the `flashlight_click` LAYER (sound.md 4.7, "if the flashlight was on")
  because `hiding_spot.gd` does not; the spot must not play it too.
- On hide entry the player clears `PFLAG_PISTOL_DRAWN` and `PFLAG_RELOADING` (tech 5.4 "pistol forced
  off"); the gun still has to holster itself on `hiding_entered` / `is_hiding()`.
- A battery swap is refused (ui_tap, then the release toggles) only while hiding, dead or already swapping.
  Inside a dark zone a 0.5 s hold with a spare swaps (verifier fix: the builder refused it, which played
  the "no spare" sound with a spare in hand); the light stays dark there and returns on leaving if relight
  applies. The 2.0 s return click and 110 % flash only play when the light can shine after the swap.
- BeamDust is hidden (`visible = false`) as well as not emitting while the torch does not shine (verifier
  fix: `flat_speck` is unshaded, so specks alive at switch-off hung visibly in the dark for 4 s).
  `FxBurst._ready` puts BeamDust on render layer 1, not 14.
- The first `breath_fear` of a new situation and the first `flashlight_buzz` when the stalker comes near
  play at once, then on their random intervals. After the gasp lockout a new press is needed to hold.
- Viewmodel bob while crouch-walking uses the walk amplitude (no crouch value in level_art B5.2).
- Leaving a dark zone without relight forces `wanted_on = false`.

## Tests and checks (verifier)

- test_player: 210 checks pass (`--fixed-fps 60`, exit 0, no error lines). Added: beam dust hidden with
  the torch off; dark zone entered on without a press relights; a swap inside the dark zone; the torch-hand
  rest point and toe-in (beam crosses the centre line at 4 m); the stop step (lands after >= half a
  stride, not after less); the standing turn scuff (EVENT 0.02) and the crouched turn (cloth LAYER, no
  event).
- Item 7 drives `set_in_dark_zone()` directly; items 9 and 10 use `Interactable` / `HidingSpotBase`
  stand-ins, not the interactables package's scenes.
- A second `--import` changes no file of the package; gdformat --check and gdlint pass on its files.
- `tools/render/render_player.gd` (run like render_look.gd, see tools/render/README.md) renders the
  player camera in a lit and a dark room, torch off / on, against a wall and sprinting. Seen on lavapipe:
  beam centred, hot spot at 3 m cream and not clipped, torch hand lower left at about the B5.2 point,
  no clipping against a wall at 0.3 m.

## Not verified

- Not run in Xogot or on a phone; no listening test. Not run with the real stalker, level, hiding_spot.gd,
  pistol or HUD (integration). Bump, landing and sprint-stop scuff and stair strides are untested.
- Bump and landing add their +2 / +4 dB and pitch on top of the sprint gait's +6 dB / 1.05 (sound.md 3.1
  can be read either way).
