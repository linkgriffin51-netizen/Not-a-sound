extends Node
## One-off headless builder (tech.md 7): builds the House tree from HouseLayout with HouseBuilder, packs
## it and saves scenes/level/house.tscn, then reloads the file, re-checks node counts and ids, prints a
## summary and quits with 0 (ok) or 1.
## Run: godot --headless --path <project> res://scenes/tools/build_house.tscn [-- --force] [-- --strict]
## Without --force an existing house.tscn is never touched (after the first hand edit in Xogot the file
## is the source of truth). --strict fails when a sub-scene had to be replaced by a placeholder.

const OUTPUT_PATH: String = "res://scenes/level/house.tscn"
const ROOM_PARTS: Array[String] = [
	"Shell", "Props", "Interactables", "Lights", "Audio", "Volume", "Points"
]
const TOP_NODES: Array[String] = [
	"Environment",
	"Nav",
	"Rooms",
	"Doors",
	"Openings",
	"Hazards",
	"Porch",
	"Backdrops",
	"CeilingDust",
	"Points",
	"Stalker",
	"Player",
]


## The overwrite rule: write when the file does not exist yet, or when --force was given.
static func may_write(file_exists: bool, force: bool) -> bool:
	return force or not file_exists


## Every instance id the house must hold (brief 4): interactables (by room), doors, the bulbs.
static func expected_interactable_ids() -> Dictionary:
	var ids: Dictionary = {}  # id -> room id
	for table: Array in [
		HouseLayoutItems.INSPECTS,
		HouseLayoutItems.STORAGES,
		HouseLayoutItems.PICKUPS,
		HouseLayoutItems.OBJECTS,
		HouseLayoutItems.HIDING,
	]:
		for row: Array in table:
			ids[StringName(row[2])] = row[0]
	for row: Array in HouseLayoutItems.LIGHTS:
		ids[StringName(row[1])] = row[0]
		ids[StringName("%s_bulb" % row[1])] = row[0]
	return ids


func _ready() -> void:
	var code: int = run(OS.get_cmdline_user_args())
	get_tree().quit(code)


func run(args: PackedStringArray) -> int:
	var force: bool = args.has("--force")
	var strict: bool = args.has("--strict")
	if not may_write(FileAccess.file_exists(OUTPUT_PATH), force):
		print(
			(
				"BUILD_HOUSE: %s exists and was not touched (pass -- --force to overwrite it)"
				% OUTPUT_PATH
			)
		)
		return 1
	var builder: HouseBuilder = HouseBuilder.new()
	var house: Node3D = builder.build()
	for path: String in builder.placeholders:
		print("BUILD_HOUSE: placeholder for missing or invalid scene %s" % path)
	for warning: String in builder.warnings:
		push_error("BUILD_HOUSE: %s" % warning)
	if strict and not builder.placeholders.is_empty():
		push_error("BUILD_HOUSE: --strict and %d placeholders" % builder.placeholders.size())
		house.free()
		return 1
	var stripped: int = _save(house, builder.instance_keys)
	if stripped < 0:
		return 1
	var problems: Array[String] = verify(OUTPUT_PATH)
	for problem: String in problems:
		push_error("BUILD_HOUSE: %s" % problem)
	if not builder.warnings.is_empty() or not problems.is_empty():
		print("BUILD_HOUSE: FAILED (%d problems)" % (problems.size() + builder.warnings.size()))
		return 1
	print("BUILD_HOUSE: removed %d override lines the builder did not set" % stripped)
	print("BUILD_HOUSE: OK, saved %s" % OUTPUT_PATH)
	return 0


## Packs `house` (and frees it), saves OUTPUT_PATH and strips foreign overrides; returns the number of
## lines stripped, or -1 on an error (reported).
func _save(house: Node3D, instance_keys: Dictionary) -> int:
	var packed: PackedScene = PackedScene.new()
	var pack_error: Error = packed.pack(house)
	house.free()
	var error: Error = pack_error
	if error == OK:
		error = ResourceSaver.save(packed, OUTPUT_PATH)
	if error != OK:
		push_error("BUILD_HOUSE: pack / save failed (%s)" % error_string(error))
		return -1
	var stripped: int = strip_foreign_overrides(OUTPUT_PATH, instance_keys)
	if stripped < 0:
		push_error("BUILD_HOUSE: could not rewrite %s" % OUTPUT_PATH)
	return stripped


## PackedScene.pack also stores values an instance root already had (e.g. exported packed arrays built
## by a constructor), which would pin another package's defaults in house.tscn. This removes, from every
## instance block, each property line the builder did not set. Returns the number of lines removed
## (-1 on an I/O error).
static func strip_foreign_overrides(path: String, allowed: Dictionary) -> int:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return -1
	var out: PackedStringArray = []
	var keep: Array = []
	var in_instance: bool = false
	var removed: int = 0
	for line: String in text.split("\n"):
		if line.begins_with("["):
			in_instance = line.begins_with("[node ") and line.contains(" instance=ExtResource(")
			if in_instance:
				keep = allowed.get(_node_path_of(line), ["transform"])
		elif in_instance and line.contains(" = "):
			if not keep.has(line.get_slice(" = ", 0)):
				removed += 1
				continue
		out.append(line)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return -1
	file.store_string("\n".join(out))
	file.close()
	return removed


## `[node name="X" parent="A/B" ...]` -> "A/B/X" ("X" when the parent is the root).
static func _node_path_of(header: String) -> String:
	var node_name: String = header.get_slice('name="', 1).get_slice('"', 0)
	var parent: String = header.get_slice('parent="', 1).get_slice('"', 0)
	return node_name if parent == "." else "%s/%s" % [parent, node_name]


## Reloads the saved file, instantiates it and checks the structure; returns the problems found and
## prints a summary.
func verify(path: String) -> Array[String]:
	var problems: Array[String] = []
	var text: String = FileAccess.get_file_as_string(path)
	var instance_count: int = text.count("instance=ExtResource(")
	if instance_count == 0:
		problems.append("the saved file has no instance=ExtResource entries")
	var scene: PackedScene = (
		ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	)
	if scene == null:
		problems.append("could not reload %s" % path)
		return problems
	var house: Node = scene.instantiate()
	if house == null:
		problems.append("could not instantiate %s" % path)
		return problems
	_check_structure(house, problems)
	var nodes: Array[Node] = house.find_children("*", "", true, false)
	var meshes: int = house.find_children("*", "MeshInstance3D", true, false).size()
	var lights: int = house.find_children("*", "Light3D", true, false).size()
	var placeholders: Array[String] = []
	for node: Node in nodes:
		if node.has_meta(&"placeholder_scene"):
			placeholders.append("%s (%s)" % [node.name, node.get_meta(&"placeholder_scene")])
	print(
		(
			"BUILD_HOUSE: summary: %d nodes, %d MeshInstance3D, %d Light3D, %d instanced scenes, %d placeholders"
			% [nodes.size() + 1, meshes, lights, instance_count, placeholders.size()]
		)
	)
	for entry: String in placeholders:
		print("BUILD_HOUSE: placeholder %s" % entry)
	house.free()
	return problems


func _check_structure(house: Node, problems: Array[String]) -> void:
	if not house is HouseLevel:
		problems.append("the root is not a HouseLevel")
	for top: String in TOP_NODES:
		if house.get_node_or_null(top) == null:
			problems.append("missing top node %s" % top)
	for room_id: StringName in Ids.ROOMS:
		var room: Node = house.get_node_or_null("Rooms/%s" % room_id)
		if room == null:
			problems.append("missing room %s" % room_id)
			continue
		for part: String in ROOM_PARTS:
			if room.get_node_or_null(part) == null:
				problems.append("room %s has no %s" % [room_id, part])
		var volume: RoomVolume = room.get_node_or_null("Volume") as RoomVolume
		if volume == null or volume.room_id != room_id or volume.get_child_count() == 0:
			problems.append("room %s has no valid RoomVolume" % room_id)
	var ids: Dictionary = expected_interactable_ids()
	for id: StringName in ids:
		var path: String = "Rooms/%s/Interactables/%s" % [ids[id], id]
		if house.get_node_or_null(path) == null:
			problems.append("missing %s" % path)
	for row: Array in HouseLayoutItems.DOORS:
		if house.get_node_or_null("Doors/%s" % row[0]) == null:
			problems.append("missing door %s" % row[0])
	for row: Array in HouseLayoutItems.HAZARDS:
		if not house.get_node_or_null("Hazards/%s" % row[0]) is HazardZone:
			problems.append("missing hazard %s" % row[0])
	for row: Array in HouseLayoutItems.EMITTERS:
		if not house.get_node_or_null("Rooms/%s/Audio/%s" % [row[1], row[0]]) is SfxEmitter3D:
			problems.append("missing emitter %s" % row[0])
	for row: Array in HouseLayoutItems.PATROL_POINTS:
		if house.get_node_or_null("Rooms/%s/Points/%s" % [row[1], row[0]]) == null:
			problems.append("missing patrol point %s" % row[0])
	for row: Array in HouseLayoutItems.POINTS:
		if house.get_node_or_null("Points/%s" % row[0]) == null:
			problems.append("missing point %s" % row[0])
	if not house.get_node_or_null("Points/title_camera") is TitleCamera:
		problems.append("missing Points/title_camera")
	for row: Array in HouseLayoutItems.OPENINGS:
		if not house.get_node_or_null("Openings/%s" % row[0]) is RoomOpening:
			problems.append("missing opening %s" % row[0])
