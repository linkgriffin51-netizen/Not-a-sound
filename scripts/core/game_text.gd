class_name GameText
extends RefCounted
## Every line of on-screen text (tech.md 3.1): brief.md 2.4, 2.5, 9.1, 9.2, 9.4 and the final copy of
## brief.md 13. The creature is only ever "it" / "It" in on-screen text.

const NOTES: Dictionary = {
	&"note_01":
	(
		"To whoever got in: Every way out is nailed shut and I'm the one who nailed it. Not to keep "
		+ "you in. To keep IT in. It sleeps under the kitchen as long as the house is quiet and dark. "
		+ "So walk soft. Keep your light low. - A. Coyle"
	),
	&"note_02":
	(
		"The front door is boarded and deadbolted. The deadbolt key is in my desk. The study is "
		+ "locked. The study key is in the boy's bank, on his shelf. You will have to break it. I "
		+ "wanted it to cost something. The pry bar is down cellar, with it. I padlocked that door "
		+ "and I am not going back for it."
	),
	&"note_03":
	(
		"(A child's crayon drawing. A tall thin figure stands at the foot of a bed. Every lamp in the "
		+ "picture has been scribbled out in black.)"
	),
	&"note_04":
	(
		"Six shots I put in it. It fell down. It got up. Bullets hurt it; they don't stop it. It runs "
		+ "off and it comes back worse. Hide where it hasn't seen you go. When it comes close, don't "
		+ "breathe. And nothing burns down cellar. My lantern died on the third step."
	),
	&"note_05":
	(
		"It comes to light like a moth, and then the light dies. I left the lamp on in the far room "
		+ "once and slipped past it the other way. It worked once."
	),
}

const OBJECTIVES: Dictionary = {
	&"obj_start": "Find a way out.",
	&"obj_front_door": "Front door: boarded and deadbolted. Find a pry bar and the key.",
	&"obj_chain": "Study key: the boy's bank. Deadbolt key: the study. Pry bar: the cellar.",
	&"obj_hide": "HIDE.",
	&"obj_study": "Get to the study. The cellar door is open now.",
	&"obj_need_crowbar": "The pry bar is in the cellar.",
	&"obj_need_key": "The deadbolt key is in the study.",
	&"obj_exit": "Get out. Front door.",
}

const THOUGHTS: Dictionary = {
	&"think_window": "Jammed solid. Not going back that way.",
	&"think_back_door": "Nailed shut. From the inside.",
	&"think_cellar_padlock": "Padlocked. From this side.",
	&"think_study_locked": "Locked.",
	&"think_boards": "I can't pull these off by hand.",
	&"think_deadbolt": "Deadbolted. Needs the key.",
	&"think_dark_zone": "Light's dead. It isn't the battery.",
}

const DEATH_LINES: Dictionary = {
	&"heard": "It heard you.",
	&"saw_light": "It saw your light.",
	&"saw_close": "You were too close.",
	&"heard_breath": "It heard you breathe.",
	&"saw_hiding": "It saw where you hid.",
}

const TUTORIALS: Dictionary = {
	&"tut_move": "Left thumb: move",  # COPY: Game Director (final copy given in brief 13)
	&"tut_look": "Right thumb: drag to look",  # COPY: Game Director (final copy given in brief 13)
	&"tut_flashlight": "Tap for light. Light can be seen",  # COPY: Game Director (brief 13)
	&"tut_crouch": "Crouch to move quietly",
	&"tut_door": "Tap: open. Hold: open quietly",
	&"tut_sprint": "Running is loud",
	&"tut_hide": "Hide before it sees you go in",  # COPY: Game Director (final copy given in brief 13)
	&"tut_hold_breath": "Hold to hold your breath",
	&"tut_peek": "Hold to peek. It can see you peek",  # COPY: Game Director (final copy given in brief 13)
	&"tut_battery_swap": "Hold the light button: new battery",  # COPY: Game Director (brief 13)
	&"tut_pistol": "A shot only drives it off. It is loud",  # COPY: Game Director (brief 13)
}

const PROMPTS: Dictionary = {
	&"open": "Open / hold: quietly",
	&"close": "Close / hold: quietly",  # COPY: Game Director (final copy given in brief 13)
	&"take": "Take",
	&"read": "Read",
	&"hide": "Hide",
	&"smash": "Smash (hold)",
	&"pry": "Pry (hold)",
	&"unlock": "Unlock (hold)",
	&"drag_open": "Drag open (hold)",  # COPY: Game Director (final copy given in brief 13)
	&"switch": "Switch",  # COPY: Game Director (final copy given in brief 13)
	&"look": "Look",  # COPY: Game Director (final copy given in brief 13)
	&"carry_full": "Can't carry more",  # COPY: Game Director (final copy given in brief 13)
}

## Screen texts of brief 9.3 / 9.4.
const SCREEN: Dictionary = {
	&"title": "NOT A SOUND",
	&"chapter": "Chapter One: The Coyle House",
	&"headphones": "Headphones strongly recommended",
	&"begin": "Begin",
	&"options": "Options",
	&"resume": "Resume",
	&"restart": "Restart",
	&"quit_to_title": "Quit to title",
	&"try_again": "Try again",
	&"to_title": "Title",
	&"time_survived": "Time survived",
	&"escaped": "YOU GOT OUT.",
	&"door_left_open": "You left the door open.",
	&"play_again": "Play again",
	&"look_sensitivity": "Look sensitivity",
	&"brightness": "Brightness",
	&"master_volume": "Master volume",
	&"noise_ring": "Noise ring",
	&"vibration": "Vibration",
}


## The text of `id` in `table` (one of the dictionaries above); "" and a warning if it has none.
static func get_text(table: Dictionary, id: StringName) -> String:
	if not table.has(id):
		push_warning("GameText: no text for id '%s'" % id)
		return ""
	return str(table[id])
