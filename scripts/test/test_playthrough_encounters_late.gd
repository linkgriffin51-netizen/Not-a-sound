extends RefCounted
## Part two of test_playthrough_encounters.gd: cases 5-8 (the pistol, light, the way out, one whole
## game). `t` is the test (its checks carry the case's name, its helpers drive the bot).

var t: PlaythroughEncountersTest = null


func _init(test: PlaythroughEncountersTest) -> void:
	t = test


func case_armed() -> void:
	pass


func case_light() -> void:
	pass


func case_way_out() -> void:
	pass


func case_whole_game() -> void:
	pass
