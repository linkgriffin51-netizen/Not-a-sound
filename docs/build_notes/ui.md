# Build notes: ui (tech.md 10.8, owner U)

Built, then independently verified and repaired. Specs in docs/specs stay the source of truth.

## What others rely on

- Main instances `scenes/ui/hud.tscn` (root `HUD`, class `Hud`) under HudLayer and `scenes/ui/screens.tscn`
  (root `Screens`) under ScreenLayer; main.tscn runs headless with both (only warning: no house.tscn).
- HUD children in draw order: `HidingOverlay`, `Vignette`, `Reticle`, `Prompt`, `StatusPanel`, `TextLines`,
  `TouchControls` (instance of touch_controls.tscn: `Stick` + 11 buttons `Interact`, `Fire`, `Reload`,
  `Crouch`, `Sprint`, `Flashlight`, `Pistol`, `Pause`, `Peek`, `HoldBreath`, `Exit`). Screens: `Title`,
  `Pause`, `Options`, `Note`, `Death`, `Escape`, `Cover` (true-black ColorRect).
- The HUD reads the player only through PlayerBase: `interaction_target_changed` (+ `get_interaction_target()`
  when it binds), `hold_progress_changed`, `hiding_entered` / `hiding_exited`, `is_hiding()`,
  `get_hiding_spot().get_peek_amount()`, `is_crouched()`, `get_movement_state()`, the PFLAG_* flags,
  `get_stamina_ratio()` / `get_battery_ratio()` / `get_breath_ratio()` / `get_magazine()` (polled every
  frame, so nothing depends on a signal at spawn). Ammo reserve = `Inventory.count(ammo)`.
- HOLD BREATH pulses only between cues `s3_lesson_started` / `s3_lesson_ended`. The P2 overlay shade reads
  `Game.stalker.get_inspected_spot()`. The tear rip keys on the spot's `tear_started`.
- The title cover fades once `Level.level_cleared` then `Level.is_ready` follow `title_requested` (at most
  `title_cover_max_s` = 5 s), or at once if house.tscn does not exist.
- gun: FIRE's 0.1 s red ring keys on `Sfx.sound_played` of group `pistol_dry` (export `dry_fire_group`).
  RELOAD visibility uses `magazine_size` = 4.
- The UI makes no noise events. UI sounds (sound.md 11): `ui_tap` 0 dB / 1.0 on menu buttons and toggles,
  +3 dB / 0.7 on BEGIN, TRY AGAIN, PLAY AGAIN, pitch 0.8 when the pause screen opens from play, -8 dB / 1.3
  per 10 % slider step, `ui_note_close` on closing a note. In-game buttons play nothing.

## Verifier fixes (this pass)

- Tutorials asked in one frame (Game.begin_play asks `tut_move` and `tut_look` together) replaced each
  other, so `tut_move` was never seen. They now queue and show in turn. The pill is capped at 640 px
  (level_art B6.2) and wraps longer text upward; its lower edge stays at y 990.
- INTERACT icon: pry / unlock / smash / take / switch / carry_full prompts show the open hand whatever the
  type (B6.3). Before, the front door showed the door icon while it was being pried or unlocked.
- Vignette: every opacity change now takes the 0.3 s blend. Before, the rate was fixed, so 25 -> 85 %
  took 0.4 s and 70 -> 85 % took 0.1 s.
- The stamina, breath and swap arcs no longer stay drawn on the frozen HUD under pause, note and options
  (they were seen in the render). The HUD now redraws the status panel on every state change.
- Options opened from pause keep the pause screen's 70 % Ink behind them, and from the title its 30 % wash
  (before, the HUD showed through at full strength).
- Note body line spacing is now 0 extra, which gives the built-in font's ~1.35 line height (B6.5). It was
  +13 px (~1.7).
- Test extended to 425 checks: a recording SfxBackend checks the dB and pitch of every UI sound above,
  INTERACT icons by target, the tutorial queue and 640 px cap, the 0.3 s vignette blends, the options backdrop.

## Deviations (kept, reviewed)

- The test is split: `scripts/test/test_ui_screens.gd` (not in the 2 tree) holds items 9-14 for gdlint's limit.
- Texts not in GameText are exported strings with level_art's values: `PAUSED`, `SURE?` (pause_screen),
  `BACK` (options_panel), `tap to close` (note_screen). The death time reads "Time survived 6:42"
  (GameText.SCREEN `time_survived`), not level_art's "You lasted 6:42". Escape run time is plain m:ss.
- Tutorial time on screen is not in the spec: export `tutorial_s` = 4.0.
- While hiding only PAUSE, PEEK, HOLD BREATH and EXIT are shown (FLASHLIGHT, PISTOL, RELOAD hidden too).
- Peek latch side is not specified: export `latch_side` = right (mask slides left; the rip goes left).
- Battery: shown while the flashlight is on and 3 s after any change of charge (per %) or spares; under
  20 % the lit segment is red and blinks while shown. With the light off and no change it stays hidden.
- P2 V4 darkening is a 40 % black rect over the whole overlay while the stalker inspects the spot.
- TouchButton is `@tool` so the rings and icons show in Xogot; its runtime logic is skipped in the editor.
- The test swaps the audio backend for a recording one and turns `Input.use_accumulated_input` off (both
  restored). It writes user://settings.cfg and restores the values at the end.

## Not verified

- Not run in Xogot or on a phone: real safe-area insets, the feel of the 40 px look steal, emulated mouse.
- Not run with the real player, stalker, hiding_spot.gd, pistol, house or Main's reload loop.
- Rendered on lavapipe (`tools/render/render_ui.gd`, see its header): play, hiding, HUD lines, every screen
  and the 1920 x 1440 layout look as B6 says. That script prints "2 resources still in use at exit" (its
  runtime stand-in scripts); the game and the test do not.
