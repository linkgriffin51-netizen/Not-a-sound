class_name Ids
extends RefCounted
## Every canonical id of brief.md section 4 as a StringName constant, plus one array per kind
## (tech.md 3.1). Instance ids that are not listed here are written as literals (&"door_cellar").

# Rooms. ROOMS fixes the render layers (2 + index), keep this order.
const ROOM_UTILITY_ROOM: StringName = &"utility_room"
const ROOM_KITCHEN: StringName = &"kitchen"
const ROOM_LIVING_ROOM: StringName = &"living_room"
const ROOM_FOYER: StringName = &"foyer"
const ROOM_HALLWAY: StringName = &"hallway"
const ROOM_BATHROOM: StringName = &"bathroom"
const ROOM_CHILD_BEDROOM: StringName = &"child_bedroom"
const ROOM_MASTER_BEDROOM: StringName = &"master_bedroom"
const ROOM_STUDY: StringName = &"study"
const ROOM_CELLAR_STAIRS: StringName = &"cellar_stairs"
const ROOM_CELLAR: StringName = &"cellar"
const ROOMS: Array[StringName] = [
	ROOM_UTILITY_ROOM,
	ROOM_KITCHEN,
	ROOM_LIVING_ROOM,
	ROOM_FOYER,
	ROOM_HALLWAY,
	ROOM_BATHROOM,
	ROOM_CHILD_BEDROOM,
	ROOM_MASTER_BEDROOM,
	ROOM_STUDY,
	ROOM_CELLAR_STAIRS,
	ROOM_CELLAR,
]

# Floor surfaces.
const SURFACE_WOOD: StringName = &"wood"
const SURFACE_CARPET: StringName = &"carpet"
const SURFACE_TILE: StringName = &"tile"
const SURFACE_CONCRETE: StringName = &"concrete"
const SURFACE_STAIRS: StringName = &"stairs"
const SURFACE_DEBRIS: StringName = &"debris"
const SURFACES: Array[StringName] = [
	SURFACE_WOOD, SURFACE_CARPET, SURFACE_TILE, SURFACE_CONCRETE, SURFACE_STAIRS, SURFACE_DEBRIS
]

# Interactable types.
const TYPE_DOOR: StringName = &"door"
const TYPE_DRAWER: StringName = &"drawer"
const TYPE_CABINET: StringName = &"cabinet"
const TYPE_LIGHT_SWITCH: StringName = &"light_switch"
const TYPE_HIDING_SPOT: StringName = &"hiding_spot"
const TYPE_PICKUP: StringName = &"pickup"
const TYPE_NOTE: StringName = &"note"
const TYPE_BREAKABLE: StringName = &"breakable"
const TYPE_FRONT_DOOR: StringName = &"front_door"
const TYPE_CELLAR_DOOR: StringName = &"cellar_door"
const TYPE_INSPECT: StringName = &"inspect"
const TYPES: Array[StringName] = [
	TYPE_DOOR,
	TYPE_DRAWER,
	TYPE_CABINET,
	TYPE_LIGHT_SWITCH,
	TYPE_HIDING_SPOT,
	TYPE_PICKUP,
	TYPE_NOTE,
	TYPE_BREAKABLE,
	TYPE_FRONT_DOOR,
	TYPE_CELLAR_DOOR,
	TYPE_INSPECT,
]

# Hiding spot kinds.
const HIDE_CLOSET: StringName = &"closet"
const HIDE_LOCKER: StringName = &"locker"
const HIDE_UNDER_BED: StringName = &"under_bed"
const HIDE_KINDS: Array[StringName] = [HIDE_CLOSET, HIDE_LOCKER, HIDE_UNDER_BED]

# Hazard / zone types.
const ZONE_CREAKY_BOARD: StringName = &"creaky_board"
const ZONE_CREAKY_TREAD: StringName = &"creaky_tread"
const ZONE_DEBRIS_PATCH: StringName = &"debris_patch"
const ZONE_DARK_ZONE: StringName = &"dark_zone"
const ZONES: Array[StringName] = [
	ZONE_CREAKY_BOARD, ZONE_CREAKY_TREAD, ZONE_DEBRIS_PATCH, ZONE_DARK_ZONE
]

# Interaction modes.
const MODE_QUICK: StringName = &"quick"
const MODE_SLOW: StringName = &"slow"

# Door states.
const DOOR_CLOSED: StringName = &"closed"
const DOOR_OPEN: StringName = &"open"
const DOOR_LOCKED: StringName = &"locked"
const DOOR_BROKEN: StringName = &"broken"
const DOOR_STATES: Array[StringName] = [DOOR_CLOSED, DOOR_OPEN, DOOR_LOCKED, DOOR_BROKEN]

# Light states.
const LIGHT_OFF: StringName = &"off"
const LIGHT_ON: StringName = &"on"
const LIGHT_BURST: StringName = &"burst"
const LIGHT_STATES: Array[StringName] = [LIGHT_OFF, LIGHT_ON, LIGHT_BURST]

# Item ids.
const ITEM_FLASHLIGHT: StringName = &"flashlight"
const ITEM_BATTERY: StringName = &"battery"
const ITEM_PISTOL: StringName = &"pistol"
const ITEM_AMMO: StringName = &"ammo"
const ITEM_KEY_STUDY: StringName = &"key_study"
const ITEM_KEY_FRONT_DOOR: StringName = &"key_front_door"
const ITEM_CROWBAR: StringName = &"crowbar"
const ITEM_NOTE_01: StringName = &"note_01"
const ITEM_NOTE_02: StringName = &"note_02"
const ITEM_NOTE_03: StringName = &"note_03"
const ITEM_NOTE_04: StringName = &"note_04"
const ITEM_NOTE_05: StringName = &"note_05"
const ITEMS: Array[StringName] = [
	ITEM_FLASHLIGHT,
	ITEM_BATTERY,
	ITEM_PISTOL,
	ITEM_AMMO,
	ITEM_KEY_STUDY,
	ITEM_KEY_FRONT_DOOR,
	ITEM_CROWBAR,
	ITEM_NOTE_01,
	ITEM_NOTE_02,
	ITEM_NOTE_03,
	ITEM_NOTE_04,
	ITEM_NOTE_05,
]

# Player movement states.
const MOVE_IDLE: StringName = &"idle"
const MOVE_WALK: StringName = &"walk"
const MOVE_SPRINT: StringName = &"sprint"
const MOVE_CROUCH_IDLE: StringName = &"crouch_idle"
const MOVE_CROUCH_WALK: StringName = &"crouch_walk"
const MOVE_HIDING: StringName = &"hiding"
const MOVE_DEAD: StringName = &"dead"
const MOVE_STATES: Array[StringName] = [
	MOVE_IDLE, MOVE_WALK, MOVE_SPRINT, MOVE_CROUCH_IDLE, MOVE_CROUCH_WALK, MOVE_HIDING, MOVE_DEAD
]

# Player flags (not states).
const PFLAG_FLASHLIGHT_ON: StringName = &"flashlight_on"
const PFLAG_PISTOL_DRAWN: StringName = &"pistol_drawn"
const PFLAG_RELOADING: StringName = &"reloading"
const PFLAG_PEEKING: StringName = &"peeking"
const PFLAG_HOLDING_BREATH: StringName = &"holding_breath"
const PFLAG_WINDED: StringName = &"winded"
const PFLAG_BUSY: StringName = &"busy"
const PLAYER_FLAGS: Array[StringName] = [
	PFLAG_FLASHLIGHT_ON,
	PFLAG_PISTOL_DRAWN,
	PFLAG_RELOADING,
	PFLAG_PEEKING,
	PFLAG_HOLDING_BREATH,
	PFLAG_WINDED,
	PFLAG_BUSY,
]

# Stalker states and sub-steps.
const STALKER_DORMANT: StringName = &"dormant"
const STALKER_BREAKOUT: StringName = &"breakout"
const STALKER_PATROL: StringName = &"patrol"
const STALKER_INVESTIGATE: StringName = &"investigate"
const STALKER_SEARCH: StringName = &"search"
const STALKER_CHASE: StringName = &"chase"
const STALKER_ATTACK: StringName = &"attack"
const STALKER_STAGGER: StringName = &"stagger"
const STALKER_RETREAT: StringName = &"retreat"
const STALKER_STATES: Array[StringName] = [
	STALKER_DORMANT,
	STALKER_BREAKOUT,
	STALKER_PATROL,
	STALKER_INVESTIGATE,
	STALKER_SEARCH,
	STALKER_CHASE,
	STALKER_ATTACK,
	STALKER_STAGGER,
	STALKER_RETREAT,
]
const SUB_LISTEN: StringName = &"listen"
const SUB_INSPECT: StringName = &"inspect"

# Game states.
const STATE_TITLE: StringName = &"title"
const STATE_PLAYING: StringName = &"playing"
const STATE_READING: StringName = &"reading"
const STATE_PAUSED: StringName = &"paused"
const STATE_DEAD: StringName = &"dead"
const STATE_ESCAPED: StringName = &"escaped"
const GAME_STATES: Array[StringName] = [
	STATE_TITLE, STATE_PLAYING, STATE_READING, STATE_PAUSED, STATE_DEAD, STATE_ESCAPED
]

# Progress flags.
const FLAG_BANK_SMASHED: StringName = &"bank_smashed"
const FLAG_STALKER_RELEASED: StringName = &"stalker_released"
const FLAG_STUDY_UNLOCKED: StringName = &"study_unlocked"
const FLAG_HAS_PISTOL: StringName = &"has_pistol"
const FLAG_HAS_KEY_FRONT_DOOR: StringName = &"has_key_front_door"
const FLAG_HAS_CROWBAR: StringName = &"has_crowbar"
const FLAG_NEST_RETURN_DONE: StringName = &"nest_return_done"
const FLAG_BOARDS_LEFT: StringName = &"boards_left"
const FLAG_DEADBOLT_UNLOCKED: StringName = &"deadbolt_unlocked"
const PROGRESS_FLAGS: Array[StringName] = [
	FLAG_BANK_SMASHED,
	FLAG_STALKER_RELEASED,
	FLAG_STUDY_UNLOCKED,
	FLAG_HAS_PISTOL,
	FLAG_HAS_KEY_FRONT_DOOR,
	FLAG_HAS_CROWBAR,
	FLAG_NEST_RETURN_DONE,
	FLAG_BOARDS_LEFT,
	FLAG_DEADBOLT_UNLOCKED,
]

# Death causes.
const DEATH_HEARD: StringName = &"heard"
const DEATH_SAW_LIGHT: StringName = &"saw_light"
const DEATH_SAW_CLOSE: StringName = &"saw_close"
const DEATH_HEARD_BREATH: StringName = &"heard_breath"
const DEATH_SAW_HIDING: StringName = &"saw_hiding"
const DEATH_CAUSES: Array[StringName] = [
	DEATH_HEARD, DEATH_SAW_LIGHT, DEATH_SAW_CLOSE, DEATH_HEARD_BREATH, DEATH_SAW_HIDING
]

# Control actions.
const ACT_INTERACT: StringName = &"interact"
const ACT_FIRE: StringName = &"fire"
const ACT_RELOAD: StringName = &"reload"
const ACT_CROUCH: StringName = &"crouch"
const ACT_SPRINT: StringName = &"sprint"
const ACT_FLASHLIGHT: StringName = &"flashlight"
const ACT_PISTOL: StringName = &"pistol"
const ACT_PAUSE: StringName = &"pause"
const ACT_PEEK: StringName = &"peek"
const ACT_HOLD_BREATH: StringName = &"hold_breath"
const ACT_EXIT_HIDE: StringName = &"exit_hide"
const ACTIONS: Array[StringName] = [
	ACT_INTERACT,
	ACT_FIRE,
	ACT_RELOAD,
	ACT_CROUCH,
	ACT_SPRINT,
	ACT_FLASHLIGHT,
	ACT_PISTOL,
	ACT_PAUSE,
	ACT_PEEK,
	ACT_HOLD_BREATH,
	ACT_EXIT_HIDE,
]

# Cues (sent with Game.cue, received on Game.cue_fired; senders in tech.md 3.1).
const CUE_S1_STIR: StringName = &"s1_stir"
const CUE_S2_STARTED: StringName = &"s2_started"
const CUE_S2_BLOW_1: StringName = &"s2_blow_1"
const CUE_S2_BLOW_2: StringName = &"s2_blow_2"
const CUE_S2_BURST: StringName = &"s2_burst"
const CUE_S2_LIGHT_BURST: StringName = &"s2_light_burst"
const CUE_S2_EMERGED: StringName = &"s2_emerged"
const CUE_S3_LESSON_STARTED: StringName = &"s3_lesson_started"
const CUE_S3_LESSON_ENDED: StringName = &"s3_lesson_ended"
const CUE_FIRST_SEARCH_ENDED: StringName = &"first_search_ended"
const CUE_S6_STARTED: StringName = &"s6_started"
const CUE_S6_STAIR_PAUSE: StringName = &"s6_stair_pause"
const CUE_S6_ENDED: StringName = &"s6_ended"
const CUE_THUNDER_INCOMING: StringName = &"thunder_incoming"
const CUE_THUNDER_STARTED: StringName = &"thunder_started"
const CUE_THUNDER_ENDED: StringName = &"thunder_ended"
const CUE_FRONT_DOOR_STARTED: StringName = &"front_door_started"
const CUE_FRONT_DOOR_OPENED: StringName = &"front_door_opened"
const CUES: Array[StringName] = [
	CUE_S1_STIR,
	CUE_S2_STARTED,
	CUE_S2_BLOW_1,
	CUE_S2_BLOW_2,
	CUE_S2_BURST,
	CUE_S2_LIGHT_BURST,
	CUE_S2_EMERGED,
	CUE_S3_LESSON_STARTED,
	CUE_S3_LESSON_ENDED,
	CUE_FIRST_SEARCH_ENDED,
	CUE_S6_STARTED,
	CUE_S6_STAIR_PAUSE,
	CUE_S6_ENDED,
	CUE_THUNDER_INCOMING,
	CUE_THUNDER_STARTED,
	CUE_THUNDER_ENDED,
	CUE_FRONT_DOOR_STARTED,
	CUE_FRONT_DOOR_OPENED,
]

# Tutorials (shown once per app launch, Game.request_tutorial).
const TUT_MOVE: StringName = &"tut_move"
const TUT_LOOK: StringName = &"tut_look"
const TUT_FLASHLIGHT: StringName = &"tut_flashlight"
const TUT_CROUCH: StringName = &"tut_crouch"
const TUT_DOOR: StringName = &"tut_door"
const TUT_SPRINT: StringName = &"tut_sprint"
const TUT_HIDE: StringName = &"tut_hide"
const TUT_HOLD_BREATH: StringName = &"tut_hold_breath"
const TUT_PEEK: StringName = &"tut_peek"
const TUT_BATTERY_SWAP: StringName = &"tut_battery_swap"
const TUT_PISTOL: StringName = &"tut_pistol"
const TUTORIALS: Array[StringName] = [
	TUT_MOVE,
	TUT_LOOK,
	TUT_FLASHLIGHT,
	TUT_CROUCH,
	TUT_DOOR,
	TUT_SPRINT,
	TUT_HIDE,
	TUT_HOLD_BREATH,
	TUT_PEEK,
	TUT_BATTERY_SWAP,
	TUT_PISTOL,
]

# Physics layer bits (tech.md section 1).
const LAYER_WORLD: int = 1
const LAYER_DOORS: int = 2
const LAYER_PLAYER: int = 4
const LAYER_STALKER: int = 8
const LAYER_INTERACTABLES: int = 16
const LAYER_ROOMS: int = 32
const LAYER_HAZARDS: int = 64

# Render layer numbers (not bits; use render_bit). Rooms are 2..12, see room_render_layer.
const RENDER_DYNAMIC: int = 1
const RENDER_PORCH: int = 13
const RENDER_VIEWMODEL: int = 14
const RENDER_HIDDEN: int = 15

# Instance ids, for validation (brief 4).
const DOOR_IDS: Array[StringName] = [
	&"door_utility",
	&"door_kitchen_hall",
	&"door_cellar",
	&"door_bathroom",
	&"door_child_bedroom",
	&"door_master_bedroom",
	&"door_study",
	&"door_front",
]
const STORAGE_IDS: Array[StringName] = [
	&"drawer_kitchen_1",
	&"drawer_kitchen_2",
	&"drawer_kitchen_3",
	&"cabinet_bathroom",
	&"drawer_living_room",
	&"drawer_child_dresser",
	&"drawer_master_nightstand_l",
	&"drawer_master_nightstand_r",
	&"drawer_study_desk_l",
	&"drawer_study_desk_r",
]
const LIGHT_IDS: Array[StringName] = [
	&"light_kitchen",
	&"light_hallway",
	&"light_living_room",
	&"light_bathroom",
	&"light_child_bedroom",
	&"light_master_bedroom",
	&"light_study",
]
const HIDING_IDS: Array[StringName] = [
	&"hide_utility_locker",
	&"hide_hall_closet",
	&"hide_foyer_closet",
	&"hide_child_bed",
	&"hide_child_closet",
	&"hide_master_bed",
	&"hide_master_wardrobe",
]
const PICKUP_IDS: Array[StringName] = [
	&"battery_01",
	&"battery_02",
	&"battery_03",
	&"battery_04",
	&"ammo_01",
	&"ammo_02",
	&"pistol",
	&"key_study",
	&"key_front_door",
	&"crowbar",
]
const NOTE_IDS: Array[StringName] = [&"note_01", &"note_02", &"note_03", &"note_04", &"note_05"]
const OTHER_IDS: Array[StringName] = [&"piggy_bank", &"window_utility", &"back_door_utility"]


## Render layer number of a room: 2 + its index in ROOMS; 1 (dynamic) for an unknown id.
static func room_render_layer(room_id: StringName) -> int:
	var index: int = ROOMS.find(room_id)
	if index < 0:
		return RENDER_DYNAMIC
	return 2 + index


## Bit value of a render layer number, for `layers` and `light_cull_mask`.
static func render_bit(layer: int) -> int:
	return 1 << (layer - 1)
