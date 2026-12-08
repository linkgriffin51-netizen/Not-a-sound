class_name Balance
extends RefCounted
## Numbers used by more than one package (tech.md 3.1). A number used by one package is an export
## in that package instead. Values are brief.md's.

# Interaction (brief 5.2).
const INTERACT_REACH_M: float = 1.8
const INTERACT_CONE_DEG: float = 10.0
const TAP_MAX_S: float = 0.3

# Hearing (brief 6.2) and thunder (brief / sound.md 9.4).
const HEARING_BASE_RADIUS_M: float = 30.0
const HOUSE_WIDE_LOUDNESS: float = 0.85
const OCCLUSION_SAME_ROOM: float = 1.0
const OCCLUSION_OTHER_ROOM: float = 0.8
const OCCLUSION_OTHER_FLOOR: float = 0.5
const THUNDER_MASK: float = 0.5
const THUNDER_ROLL_S: float = 4.0

# Death and escape timelines (tech.md 3.4).
const DEATH_WRENCH_S: float = 0.3
const DEATH_CUT_S: float = 0.9
const DEATH_SILENCE_S: float = 2.0
const DEATH_BUTTONS_DELAY_S: float = 1.5
const ESCAPE_FADE_S: float = 0.5
const ESCAPE_DOOR_CREAK_S: float = 4.0
const ESCAPE_BUTTONS_S: float = 6.0

# Attack and hidden kills.
const KILL_REACH_M: float = 1.2
const ATTACK_S: float = 0.6
const TEAR_OPEN_S: float = 1.0  # a hidden kill: from tear_open() to death
const TEAR_RIP_S: float = 0.55  # the moment the front is open

# Below this y a position is on the cellar level.
const FLOOR_SPLIT_Y: float = -1.3

# Hiding spot kinds (brief 7). Angles in degrees, times in seconds, heights in metres.
const HIDE_KIND_DATA: Dictionary = {
	&"closet":
	{
		"enter_s": 0.8,
		"exit_s": 0.6,
		"eye_height": 1.55,
		"yaw_deg": 25.0,
		"pitch_min_deg": -15.0,
		"pitch_max_deg": 15.0,
		"peek_yaw_deg": 60.0,
		"peek_pitch_max_deg": 15.0,
		"peek_open_s": 0.3,
		"peek_close_s": 0.2,
	},
	&"locker":
	{
		"enter_s": 0.6,
		"exit_s": 0.5,
		"eye_height": 1.55,
		"yaw_deg": 15.0,
		"pitch_min_deg": -10.0,
		"pitch_max_deg": 10.0,
		"peek_yaw_deg": 50.0,
		"peek_pitch_max_deg": 10.0,
		"peek_open_s": 0.3,
		"peek_close_s": 0.2,
	},
	&"under_bed":
	{
		"enter_s": 1.4,
		"exit_s": 1.2,
		"eye_height": 0.25,
		"yaw_deg": 40.0,
		"pitch_min_deg": -10.0,
		"pitch_max_deg": 4.0,
		"peek_yaw_deg": 70.0,
		"peek_pitch_max_deg": 25.0,
		"peek_open_s": 0.3,
		"peek_close_s": 0.2,
	},
}
