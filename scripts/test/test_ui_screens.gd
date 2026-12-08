extends RefCounted
## Second half of the ui acceptance test (tech.md 10.8 items 9-14), preloaded by test_ui.gd and run
## on its scene: text lines, vignette, hiding overlay, the HOLD BREATH lesson pulse, the screens and
## the options. `t` is the running test_ui.gd (a TestCase).

var t: TestCase = null
var hud: Hud = null
var screens: Screens = null
var tc: TouchControls = null
var player: PlayerBase = null


func run_checks(test: TestCase) -> void:
	t = test
	hud = test.get(&"hud")
	screens = test.get(&"screens")
	tc = test.get(&"tc")
	player = test.get(&"player")
	await _check_09_text_lines()
	await _check_10_vignette()
	await _check_11_hiding_overlay()
	await _check_12_lesson_pulse()
	await _check_13_screens()
	await _check_14_options()


func _sounds() -> Array[StringName]:
	return t.get(&"sounds")


func _spot(kind: String) -> HidingSpotBase:
	return t.call(&"make_spot", kind)


# ---- 9. text lines


func _check_09_text_lines() -> void:
	var lines: TextLines = hud.text_lines
	await t.wait_s(5.5)
	Game.show_objective(&"obj_front_door")
	await t.wait_frames(1)
	t.check(lines.is_line_shown(&"objective"), "9: objective shown")
	t.check_eq(
		lines.get_line_text(&"objective"),
		GameText.get_text(GameText.OBJECTIVES, &"obj_front_door"),
		"9: objective text from GameText"
	)
	await t.wait_s(4.8)
	t.check(lines.is_line_shown(&"objective"), "9: objective still up at 4.8 s")
	await t.wait_s(0.6)
	t.check(not lines.is_line_shown(&"objective"), "9: objective gone after 5 s (+0.3 s fade)")
	Game.show_objective(&"obj_hide")
	await t.wait_s(2.8)
	t.check(lines.is_line_shown(&"objective"), "9: obj_hide up at 2.8 s")
	await t.wait_s(0.6)
	t.check(not lines.is_line_shown(&"objective"), "9: obj_hide gone after 3 s")
	Game.show_thought(&"think_window")
	await t.wait_frames(1)
	t.check(lines.is_line_shown(&"thought"), "9: thought shown")
	await t.wait_s(3.3)
	t.check(lines.is_line_shown(&"thought"), "9: thought still up at 3.3 s")
	await t.wait_s(0.6)
	t.check(not lines.is_line_shown(&"thought"), "9: thought gone after 3.5 s")
	Game.request_tutorial(Ids.TUT_PEEK)
	await t.wait_frames(1)
	t.check(lines.is_line_shown(&"tutorial"), "9: tutorial shown")
	t.check_eq(
		lines.get_line_text(&"tutorial"),
		GameText.get_text(GameText.TUTORIALS, Ids.TUT_PEEK),
		"9: tutorial text from GameText"
	)
	await t.wait_s(lines.tutorial_s + 0.5)
	t.check(not lines.is_line_shown(&"tutorial"), "9: tutorial goes away")
	Game.request_tutorial(Ids.TUT_PEEK)
	Game.tutorial_requested.emit(Ids.TUT_PEEK, "again")
	await t.wait_frames(2)
	t.check(not lines.is_line_shown(&"tutorial"), "9: a tutorial id shows once")
	var pill: Control = lines.get_node(^"Tutorial")
	t.check_near(pill.position.y + pill.size.y, 990.0, 0.5, "9: tutorial pill lower edge at y 990")
	# Two tutorials asked in one frame (Game.begin_play: tut_move and tut_look) both show, in turn.
	Game.tutorial_requested.emit(&"test_tut_a", "First tutorial")
	Game.tutorial_requested.emit(&"test_tut_b", "Second tutorial")
	await t.wait_frames(1)
	t.check_eq(
		lines.get_line_text(&"tutorial"), "First tutorial", "9: first of two tutorials shows"
	)
	await t.wait_s(lines.tutorial_s - 0.2)
	t.check_eq(lines.get_line_text(&"tutorial"), "First tutorial", "9: first stays its full time")
	await t.wait_s(lines.fade_s + 0.4)
	t.check(lines.is_line_shown(&"tutorial"), "9: second tutorial follows")
	t.check_eq(lines.get_line_text(&"tutorial"), "Second tutorial", "9: second tutorial not lost")
	await t.wait_s(lines.tutorial_s + lines.fade_s + 0.2)
	var long_text: String = "A much longer tutorial line than any in the game, to see it wrap at 640"
	Game.tutorial_requested.emit(&"test_tut_long", long_text)
	await t.wait_frames(2)
	t.check(pill.size.x <= 640.5, "9: tutorial pill at most 640 px wide (got %s)" % pill.size.x)
	t.check_near(pill.position.y + pill.size.y, 990.0, 0.5, "9: wrapped pill keeps its lower edge")
	t.check_near(pill.position.x + pill.size.x * 0.5, 960.0, 0.5, "9: pill centred")
	await t.wait_s(lines.tutorial_s + lines.fade_s + 0.2)


# ---- 10. vignette


func _check_10_vignette() -> void:
	var v: Vignette = hud.vignette
	await t.wait_s(0.4)
	t.check_near(v.modulate.a, 0.25, 0.001, "10: vignette 25 % in play")
	var spot: HidingSpotBase = _spot("closet")
	player.enter_hiding(spot)
	await t.wait_s(0.2)
	t.check(v.modulate.a > 0.3 and v.modulate.a < 0.69, "10: blending toward 70 % at 0.2 s")
	await t.wait_s(0.13)
	t.check_near(v.modulate.a, 0.70, 0.001, "10: vignette 70 % hiding (0.3 s blend)")
	var pulses: int = v.get_pulse_count()
	Sfx.play(&"heartbeat")
	await t.wait_frames(2)
	t.check_eq(v.get_pulse_count(), pulses, "10: no heartbeat pulse unless holding breath")
	player.set_flag(Ids.PFLAG_HOLDING_BREATH, true)
	await t.wait_s(0.2)
	t.check(v.modulate.a < 0.84, "10: 70 -> 85 % takes the 0.3 s blend too")
	await t.wait_s(0.13)
	t.check_near(v.modulate.a, 0.85, 0.001, "10: vignette 85 % holding breath")
	t.check_near(v.scale.x, 1.0, 0.0001, "10: no beat before a heartbeat")
	Sfx.play(&"heartbeat")
	t.check_eq(v.get_pulse_count(), pulses + 1, "10: one heartbeat -> exactly one pulse")
	await t.wait_frames(1)
	t.check(v.scale.x > 1.02 and v.scale.x <= 1.03 + 0.0001, "10: pulse jumps to 1.03")
	await t.wait_s(0.2)
	t.check_near(v.scale.x, 1.0, 0.0001, "10: eases back to 1.00 in 0.15 s")
	t.check_eq(v.get_pulse_count(), pulses + 1, "10: still exactly one pulse")
	player.set_flag(Ids.PFLAG_HOLDING_BREATH, false)
	player.exit_hiding()
	await t.wait_s(0.4)
	t.check_near(v.modulate.a, 0.25, 0.001, "10: back to 25 % after hiding")
	spot.queue_free()


# ---- 11. hiding overlay


func _check_11_hiding_overlay() -> void:
	var overlay: HidingOverlay = hud.hiding_overlay
	var view: Vector2 = hud.size
	t.check(not overlay.visible, "11: no overlay in play")
	for kind: String in ["closet", "locker", "under_bed"]:
		var spot: HidingSpotBase = _spot(kind)
		player.enter_hiding(spot)
		await t.wait_frames(1)
		t.check(overlay.visible, "11: %s overlay shown on hiding_entered" % kind)
		t.check(
			overlay.texture == overlay.overlays[StringName(kind)],
			"11: %s texture follows kind" % kind
		)
		t.check_eq(
			overlay.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED, "11: covered, cropped"
		)
		t.check_eq(overlay.get_mask_offset(), Vector2.ZERO, "11: %s closed at peek 0" % kind)
		spot.set_peek_amount(1.0)
		await t.wait_frames(1)
		var offset: Vector2 = overlay.get_mask_offset()
		match kind:
			"closet":
				t.check_near(absf(offset.x), 0.28 * view.x, 0.01, "11: closet opens 28 % wide")
			"locker":
				t.check_near(absf(offset.x), 0.22 * view.x, 0.01, "11: locker opens 22 % wide")
			"under_bed":
				t.check_near(-offset.y, 0.40 * view.y, 0.01, "11: bed mask lifts to the top 15 %")
		spot.set_peek_amount(0.5)
		await t.wait_frames(1)
		t.check_near(
			overlay.get_mask_offset().length(),
			offset.length() * 0.5,
			0.01,
			"11: %s half peek" % kind
		)
		spot.set_peek_amount(0.0)
		if kind == "under_bed":
			player.exit_hiding()
			await t.wait_frames(1)
			t.check(not overlay.visible, "11: overlay hidden after hiding_exited")
		else:
			spot.tear_open()
			await t.wait_s(0.3)
			t.check(overlay.visible, "11: %s mask still on 0.3 s into the tear" % kind)
			t.check_eq(
				overlay.get_mask_offset(), Vector2.ZERO, "11: %s not moved before 0.4 s" % kind
			)
			await t.wait_s(0.2)
			t.check(overlay.get_mask_offset().length() > 0.0, "11: %s ripping by 0.5 s" % kind)
			await t.wait_s(0.05)
			t.check(not overlay.visible, "11: %s mask gone by 0.55 s" % kind)
			player.exit_hiding()
			await t.wait_frames(1)
			t.check(not overlay.visible, "11: %s stays hidden after hiding_exited" % kind)
		spot.queue_free()
		await t.wait_frames(1)


# ---- 12. HOLD BREATH lesson pulse


func _check_12_lesson_pulse() -> void:
	var button: TouchButton = tc.get_button(Ids.ACT_HOLD_BREATH)
	var spot: HidingSpotBase = _spot("closet")
	player.enter_hiding(spot)
	var peak: float = await _max_scale(button, 0.8)
	t.check_near(peak, 1.0, 0.0001, "12: HOLD BREATH does not pulse before the cue")
	Game.cue(Ids.CUE_S3_LESSON_STARTED)
	peak = await _max_scale(button, 0.8)
	t.check(tc.is_lesson_pulsing(), "12: pulsing after s3_lesson_started")
	t.check(peak > 1.07 and peak <= 1.0801, "12: pulses to scale 1.08 (got %s)" % peak)
	Game.cue(Ids.CUE_S3_LESSON_ENDED)
	await t.wait_frames(1)
	peak = await _max_scale(button, 0.8)
	t.check(not tc.is_lesson_pulsing(), "12: stops at s3_lesson_ended")
	t.check_near(peak, 1.0, 0.0001, "12: no pulse after the lesson")
	player.exit_hiding()
	spot.queue_free()
	await t.wait_frames(1)


func _max_scale(control: Control, seconds: float) -> float:
	var peak: float = 0.0
	for i: int in roundi(seconds * 60.0):
		await t.wait_frames(1)
		peak = maxf(peak, control.scale.x)
	return peak


# ---- 13. screens


func _check_13_screens() -> void:
	await _screens_pause()
	await _screens_title()
	await _screens_note()
	await _screens_death()
	await _screens_escape()


func _screens_pause() -> void:
	t.check(screens.get_active_panel() == null, "13: no panel in play")
	t.check_near(screens.get_cover_alpha(), 0.0, 0.001, "13: cover clear in play")
	var sounds: Array[StringName] = _sounds()
	sounds.clear()
	t.call(&"clear_voices")
	var at: Vector2 = tc.get_button(Ids.ACT_PAUSE).get_centre()
	t.call(&"touch", 8, at, true)
	await t.wait_frames(1)
	t.call(&"touch", 8, at, false)
	await t.wait_frames(1)
	t.check_eq(Game.state, Ids.STATE_PAUSED, "13: PAUSE button pauses")
	t.check(screens.get_active_panel() == screens.pause_screen, "13: pause panel shown")
	t.check(sounds.has(&"ui_tap"), "13: pause opens with ui_tap")
	t.call(&"check_voice", &"ui_tap", 0.0, 0.8, "13 pause opens")
	t.call(&"clear_voices")
	t.check_eq(
		screens.pause_screen.get_objective_text(),
		GameText.get_text(GameText.OBJECTIVES, Game.current_objective),
		"13: pause shows the current objective"
	)
	t.check(not Controls.is_held(Ids.ACT_PAUSE), "13: PAUSE released")
	screens.pause_screen.get_button(&"resume").pressed.emit()
	await t.wait_frames(1)
	t.check_eq(Game.state, Ids.STATE_PLAYING, "13: RESUME calls Game.resume")
	t.call(&"check_voice", &"ui_tap", 0.0, 1.0, "13 RESUME")
	Game.pause()
	await t.wait_frames(1)
	var restart: Button = screens.pause_screen.get_button(&"restart")
	restart.pressed.emit()
	await t.wait_frames(1)
	t.check_eq(restart.text, screens.pause_screen.sure_text, "13: RESTART asks SURE?")
	t.check_eq(Game.state, Ids.STATE_PAUSED, "13: one tap does not restart")
	await t.wait_s(3.2)
	t.check_eq(restart.text, "RESTART", "13: SURE? lapses after 3 s")
	var runs: Array[int] = [0]
	var on_run: Callable = func() -> void: runs[0] += 1
	Game.run_requested.connect(on_run)
	restart.pressed.emit()
	restart.pressed.emit()
	await t.wait_frames(1)
	t.check_eq(runs[0], 1, "13: two taps on RESTART call Game.start_run")
	t.check_near(screens.get_cover_alpha(), 1.0, 0.001, "13: cover black on run_requested")
	Game.begin_play()
	await t.wait_s(0.6)
	t.check_near(screens.get_cover_alpha(), 0.0, 0.001, "13: cover faded out on run_started")
	Game.run_requested.disconnect(on_run)


func _screens_title() -> void:
	Game.pause()
	await t.wait_frames(1)
	var quit: Button = screens.pause_screen.get_button(&"quit")
	quit.pressed.emit()
	quit.pressed.emit()
	await t.wait_frames(2)
	t.check_eq(Game.state, Ids.STATE_TITLE, "13: QUIT TO TITLE calls Game.go_to_title")
	t.check(screens.get_active_panel() == screens.title, "13: title panel shown")
	t.check(not hud.visible, "13: HUD hidden on the title")
	t.check_eq(screens.title.get_title_text(), "NOT A SOUND", "13: title text")
	var sounds: Array[StringName] = _sounds()
	sounds.clear()
	screens.title.get_options_button().pressed.emit()
	await t.wait_frames(1)
	t.check(screens.get_active_panel() == screens.options, "13: OPTIONS opens the options panel")
	var shade: ColorRect = screens.options.get_node(^"Shade")
	t.check_near(shade.color.a, 0.3, 0.001, "13: options over the title keep its 30 % wash")
	screens.options.get_back_button().pressed.emit()
	await t.wait_frames(1)
	t.check(screens.get_active_panel() == screens.title, "13: BACK returns to the title")
	t.call(&"check_voice", &"ui_tap", 0.0, 1.0, "13 title OPTIONS / BACK")
	t.call(&"clear_voices")
	screens.title.get_begin_button().pressed.emit()
	await t.wait_frames(1)
	t.call(&"check_voice", &"ui_tap", 3.0, 0.7, "13 BEGIN")
	t.check(sounds.count(&"ui_tap") >= 3, "13: title buttons tap (options, back, begin)")
	t.check_near(screens.get_cover_alpha(), 1.0, 0.001, "13: BEGIN -> black cover")
	Game.begin_play()
	await t.wait_s(0.6)
	t.check_eq(Game.state, Ids.STATE_PLAYING, "13: BEGIN starts a run")
	t.check(screens.get_active_panel() == null, "13: no panel once playing")


func _screens_note() -> void:
	Game.open_note(Ids.ITEM_NOTE_01)
	await t.wait_frames(1)
	t.check_eq(Game.state, Ids.STATE_READING, "13: state reading")
	t.check(screens.get_active_panel() == screens.note, "13: note panel shown")
	var full: String = GameText.get_text(GameText.NOTES, Ids.ITEM_NOTE_01)
	t.check_eq(screens.note.get_signature_text(), "- A. Coyle", "13: signature on its own line")
	t.check_eq(
		screens.note.get_body_text() + " " + screens.note.get_signature_text(),
		full,
		"13: note text"
	)
	var sounds: Array[StringName] = _sounds()
	sounds.clear()
	t.call(&"clear_voices")
	screens.note.get_close_button().pressed.emit()
	await t.wait_frames(1)
	t.call(&"check_voice", &"ui_note_close", 0.0, 1.0, "13 note closed")
	t.check_eq(Game.state, Ids.STATE_PLAYING, "13: tap closes the note (Game.close_note)")
	t.check(sounds.has(&"ui_note_close"), "13: note closes with ui_note_close")
	Game.open_note(Ids.ITEM_NOTE_03)
	await t.wait_frames(1)
	var drawing: Control = screens.note.get_node(^"Paper/Drawing")
	t.check(drawing.visible, "13: note_03 shows the crayon drawing")
	t.check_eq(drawing.size, Vector2(640, 480), "13: drawing at 640 x 480")
	t.check_eq(
		screens.note.get_body_text(),
		GameText.get_text(GameText.NOTES, Ids.ITEM_NOTE_03),
		"13: note_03 caption"
	)
	screens.note.get_close_button().pressed.emit()
	await t.wait_frames(1)
	t.check_eq(Game.state, Ids.STATE_PLAYING, "13: note_03 closed")


func _screens_death() -> void:
	var spot: HidingSpotBase = _spot("locker")
	player.enter_hiding(spot)
	await t.wait_frames(1)
	Game.run_time_s = 402.4
	Game.kill_player(Ids.DEATH_HEARD)
	await t.wait_frames(1)
	t.check(not hud.hiding_overlay.visible, "13: hiding overlay removed at player_died")
	await t.wait_s(Balance.DEATH_CUT_S - 3.0 / 60.0)
	t.check(screens.get_cover_alpha() < 1.0, "13: no cut before DEATH_CUT_S")
	await t.wait_frames(3)
	t.check_near(screens.get_cover_alpha(), 1.0, 0.0001, "13: cover opaque at DEATH_CUT_S")
	t.check(screens.cover.color.is_equal_approx(Color.BLACK), "13: true black")
	t.check_eq(screens.death.get_line_text(), "It heard you.", "13: death line, heard")
	t.check_eq(screens.death.get_time_text(), "Time survived 6:42", "13: time survived")
	await t.wait_s(2.5)
	t.check(screens.get_active_panel() == screens.death, "13: death panel")
	t.check(screens.death.get_line_alpha() > 0.4, "13: death line fading in after 2 s of black")
	t.check(not screens.death.are_buttons_shown(), "13: death buttons not yet")
	await t.wait_s(1.2)
	t.check(screens.death.are_buttons_shown(), "13: death buttons at 4.4 s")
	player.exit_hiding()
	spot.queue_free()
	t.call(&"clear_voices")
	screens.death.get_try_again_button().pressed.emit()
	await t.wait_frames(1)
	t.call(&"check_voice", &"ui_tap", 3.0, 0.7, "13 TRY AGAIN")
	t.check_near(screens.get_cover_alpha(), 1.0, 0.001, "13: TRY AGAIN -> cover for the reload")
	Game.begin_play()
	await t.wait_frames(1)
	t.check_eq(Game.state, Ids.STATE_PLAYING, "13: TRY AGAIN restarts")
	for cause: StringName in Ids.DEATH_CAUSES:
		Game.kill_player(cause)
		await t.wait_frames(1)
		t.check_eq(
			screens.death.get_line_text(),
			GameText.get_text(GameText.DEATH_LINES, cause),
			"13: death line for %s" % cause
		)
		Game.start_run()
		Game.begin_play()
		await t.wait_frames(1)
	Game.kill_player(Ids.DEATH_SAW_CLOSE)
	await t.wait_s(Balance.DEATH_CUT_S + Balance.DEATH_SILENCE_S + Balance.DEATH_BUTTONS_DELAY_S)
	t.call(&"clear_voices")
	screens.death.get_title_button().pressed.emit()
	await t.wait_frames(1)
	t.call(&"check_voice", &"ui_tap", 0.0, 1.0, "13 death TITLE")
	t.check_eq(Game.state, Ids.STATE_TITLE, "13: death TITLE calls Game.go_to_title")
	t.call(&"begin_test_run")
	await t.wait_s(0.6)


func _screens_escape() -> void:
	Game.run_time_s = 61.0
	Game.escape()
	await t.wait_s(0.25)
	t.check_near(screens.get_cover_alpha(), 0.5, 0.05, "13: escape fades to black over 0.5 s")
	await t.wait_s(0.3)
	t.check(screens.get_active_panel() == screens.escape_screen, "13: escape panel after the fade")
	var esc: EscapeScreen = screens.escape_screen
	t.check_eq(esc.get_heading_text(), "YOU GOT OUT.", "13: YOU GOT OUT.")
	t.check_eq(esc.get_run_time_text(), "1:01", "13: run time")
	await t.wait_s(3.3)
	t.check_near(esc.get_door_line_alpha(), 0.0, 0.0001, "13: door line not before 4 s")
	await t.wait_s(1.0)
	t.check(esc.get_door_line_alpha() > 0.1, "13: door line fading in after 4 s")
	t.check_eq(esc.get_door_line_text(), "You left the door open.", "13: door line text")
	t.check(not esc.are_buttons_shown(), "13: escape buttons not yet")
	await t.wait_s(1.3)
	t.check(esc.are_buttons_shown(), "13: escape buttons at 6 s")
	t.call(&"clear_voices")
	esc.get_play_again_button().pressed.emit()
	await t.wait_frames(1)
	t.call(&"check_voice", &"ui_tap", 3.0, 0.7, "13 PLAY AGAIN")
	t.check_near(screens.get_cover_alpha(), 1.0, 0.001, "13: PLAY AGAIN -> black cover")
	Game.begin_play()
	await t.wait_s(0.6)
	t.check_eq(Game.state, Ids.STATE_PLAYING, "13: PLAY AGAIN starts a run")


# ---- 14. options


func _check_14_options() -> void:
	Game.pause()
	await t.wait_frames(1)
	screens.pause_screen.get_button(&"options").pressed.emit()
	await t.wait_frames(1)
	var opt: OptionsPanel = screens.options
	t.check(screens.get_active_panel() == opt, "14: options from pause")
	var shade: ColorRect = opt.get_node(^"Shade")
	t.check_near(shade.color.a, 0.7, 0.001, "14: options keep the pause screen's 70 % Ink")
	var bright: HSlider = opt.get_slider(&"brightness")
	t.check_near(bright.min_value, 0.5, 0.0001, "14: brightness slider from 0.5")
	t.check_near(bright.max_value, 2.0, 0.0001, "14: brightness slider to 2.0")
	var sens: HSlider = opt.get_slider(&"look_sensitivity")
	t.check_near(sens.min_value, 0.5, 0.0001, "14: sensitivity slider from 0.5")
	t.check_near(sens.max_value, 2.0, 0.0001, "14: sensitivity slider to 2.0")
	var sounds: Array[StringName] = _sounds()
	sounds.clear()
	t.call(&"clear_voices")
	sens.value = 1.5
	await t.wait_frames(1)
	t.call(&"check_voice", &"ui_tap", -8.0, 1.3, "14 slider 10 % step")
	t.call(&"clear_voices")
	sens.value = 1.45
	await t.wait_frames(1)
	t.check_near(Settings.look_sensitivity, 1.45, 0.0001, "14: a small slider move is applied")
	t.check(sounds.count(&"ui_tap") == 1, "14: no tick within one 10 % step")
	bright.value = 1.7
	opt.get_slider(&"master_volume").value = 0.4
	opt.get_toggle(&"noise_ring").button_pressed = false
	t.call(&"clear_voices")
	opt.get_toggle(&"vibration").button_pressed = false
	await t.wait_frames(1)
	t.call(&"check_voice", &"ui_tap", 0.0, 1.0, "14 toggle")
	t.check(sounds.count(&"ui_tap") >= 5, "14: slider steps and toggles tap")
	sens.value = 1.5
	t.check_near(Settings.look_sensitivity, 1.5, 0.0001, "14: sensitivity applied")
	t.check_near(Settings.brightness, 1.7, 0.0001, "14: brightness applied")
	t.check_near(Settings.master_volume, 0.4, 0.0001, "14: volume applied")
	t.check(not Settings.noise_ring, "14: noise ring off")
	t.check(not Settings.vibration, "14: vibration off")
	Settings.look_sensitivity = 1.0
	Settings.brightness = 1.0
	Settings.noise_ring = true
	Settings.load_settings()
	t.check_near(Settings.look_sensitivity, 1.5, 0.0001, "14: sensitivity survives load_settings")
	t.check_near(Settings.brightness, 1.7, 0.0001, "14: brightness survives load_settings")
	t.check_near(Settings.master_volume, 0.4, 0.0001, "14: volume survives load_settings")
	t.check(not Settings.noise_ring, "14: noise ring survives load_settings")
	t.check(not Settings.vibration, "14: vibration survives load_settings")
	bright.value = 2.5
	t.check_near(Settings.brightness, 2.0, 0.0001, "14: brightness tops out at 2.0")
	opt.get_back_button().pressed.emit()
	await t.wait_frames(1)
	t.check(screens.get_active_panel() == screens.pause_screen, "14: BACK returns to pause")
	opt.open()
	t.check_near(opt.get_slider(&"look_sensitivity").value, 1.5, 0.0001, "14: panel reads Settings")
	opt.get_back_button().pressed.emit()
	Game.resume()
	await t.wait_frames(1)
