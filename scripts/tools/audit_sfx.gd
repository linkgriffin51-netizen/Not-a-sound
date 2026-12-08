class_name AuditSfx
extends Node
## Manifest and sound-hook audit (tech.md 4.13). Headless:
##   godot --headless --path projects/not-a-sound res://scenes/tools/audit_sfx.tscn [-- --strict]
## (1) Manifest: unique ids, required fields and ranges, file path, .ogg iff loop, bus in the layout,
## audio file on disk. (2) Hooks: instantiates every scene under res://scenes/ (not test/, not tools/)
## without adding it to the tree and reads every `sfx_*` / `sfxp_*` property and every Dictionary /
## Array property named `*_groups` / `*_layers`, plus the `sound:` triggers of `ducks` and `rain_states`.
## (3) Lists manifest groups no hook references and every referenced group that cannot play.
## Prints a table; exit code 1 on any [err] line when run with `-- --strict`.

const MANIFEST_PATH: String = "res://assets/audio/sfx_manifest.json"
const SCENES_ROOT: String = "res://scenes/"
const SKIPPED_DIRS: Array[String] = ["res://scenes/test/", "res://scenes/tools/"]
const REQUIRED_FIELDS: Array[String] = [
	"id",
	"group",
	"category",
	"file",
	"loop",
	"priority",
	"spatial",
	"bus",
	"volume_db",
	"pitch_random",
	"max_distance",
	"noise_loudness",
]
## Keys of a nested Dictionary that are not group names (fallback rows).
const NON_GROUP_KEYS: Array[String] = ["group", "volume_db", "pitch"]
## Exported Arrays of trigger rows whose `sound:<group>` triggers name groups.
const TRIGGER_TABLES: Array[String] = ["ducks", "rain_states"]
const TRIGGER_KEYS: Array[String] = ["start", "stop", "on"]

## Run the whole audit and quit when the scene starts (false: tests drive it).
@export var run_on_ready: bool = true
@export var strict: bool = false

var errors: PackedStringArray = PackedStringArray()
var warnings: PackedStringArray = PackedStringArray()
var notes: PackedStringArray = PackedStringArray()
var missing_files: PackedStringArray = PackedStringArray()
var manifest_groups: Dictionary = {}  # group -> clip count
var referenced: Dictionary = {}  # group -> PackedStringArray of "where" strings


func _ready() -> void:
	if not run_on_ready:
		return
	var strict_mode: bool = strict or OS.get_cmdline_user_args().has("--strict")
	var code: int = run_audit(strict_mode)
	get_tree().quit(code)


## The whole audit; prints the report and returns the exit code.
func run_audit(strict_mode: bool) -> int:
	clear()
	audit_manifest(MANIFEST_PATH)
	for path: String in find_scenes(SCENES_ROOT):
		audit_scene_file(path)
	audit_references()
	print_report()
	return exit_code(strict_mode)


## 1 when run with --strict and any [err] line was found, else 0 (tech.md 4.13).
func exit_code(strict_mode: bool) -> int:
	return 1 if strict_mode and not errors.is_empty() else 0


func clear() -> void:
	errors.clear()
	warnings.clear()
	notes.clear()
	missing_files.clear()
	manifest_groups.clear()
	referenced.clear()


func audit_manifest(path: String) -> void:
	if not FileAccess.file_exists(path):
		errors.append("manifest %s does not exist" % path)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not ((data as Dictionary).get("clips") is Array):
		errors.append('manifest %s is not {"version": 1, "clips": [...]}' % path)
		return
	var ids: Dictionary = {}
	for entry: Variant in (data as Dictionary)["clips"]:
		if not (entry is Dictionary):
			errors.append("manifest: a clip entry is not an object")
			continue
		var clip: Dictionary = entry as Dictionary
		var id: String = str(clip.get("id", ""))
		if ids.has(id):
			errors.append("manifest: id '%s' appears twice" % id)
		ids[id] = true
		_audit_clip(clip, id)


func _audit_clip(clip: Dictionary, id: String) -> void:
	for field: String in REQUIRED_FIELDS:
		if not clip.has(field):
			errors.append("manifest %s: field '%s' missing" % [id, field])
	var group: String = str(clip.get("group", ""))
	manifest_groups[group] = int(manifest_groups.get(group, 0)) + 1
	_check_range(id, "volume_db", clip, -40.0, 12.0)
	_check_range(id, "pitch_random", clip, 0.0, 0.5)
	_check_range(id, "max_distance", clip, 0.0, 100.0)
	_check_range(id, "noise_loudness", clip, 0.0, 1.0)
	var spatial: String = str(clip.get("spatial", ""))
	if spatial != "2d" and spatial != "3d":
		errors.append("manifest %s: spatial '%s' is not 2d / 3d" % [id, spatial])
	elif spatial == "3d" and float(clip.get("max_distance", 0.0)) <= 0.0:
		errors.append("manifest %s: a 3d clip needs max_distance > 0" % id)
	if not ["P0", "P1", "P2"].has(str(clip.get("priority", ""))):
		errors.append("manifest %s: priority '%s'" % [id, clip.get("priority", "")])
	var looped: bool = bool(clip.get("loop", false))
	var extension: String = "ogg" if looped else "wav"
	var expected: String = (
		"res://assets/audio/sfx/%s/%s.%s" % [clip.get("category", ""), id, extension]
	)
	var file: String = str(clip.get("file", ""))
	if file != expected:
		errors.append(
			"manifest %s: file '%s', expected '%s' (.ogg iff loop)" % [id, file, expected]
		)
	var bus: String = str(clip.get("bus", ""))
	if AudioServer.get_bus_index(bus) < 0:
		errors.append("manifest %s: bus '%s' is not in the bus layout" % [id, bus])
	if file != "" and not ResourceLoader.exists(file):
		missing_files.append(id)
		warnings.append("missing file: %s (%s)" % [file, group])


func _check_range(id: String, field: String, clip: Dictionary, low: float, high: float) -> void:
	if not clip.has(field):
		return
	var value: Variant = clip[field]
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		errors.append("manifest %s: %s is not a number" % [id, field])
	elif float(value) < low or float(value) > high:
		errors.append("manifest %s: %s = %s outside %s..%s" % [id, field, value, low, high])


## Every .tscn under `root`, minus the skipped folders, sorted.
func find_scenes(root: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if SKIPPED_DIRS.has(root):
		return result
	var dir: DirAccess = DirAccess.open(root)
	if dir == null:
		return result
	for file_name: String in dir.get_files():
		if file_name.ends_with(".tscn"):
			result.append(root + file_name)
	for sub: String in dir.get_directories():
		result.append_array(find_scenes(root + sub + "/"))
	result.sort()
	return result


func audit_scene_file(path: String) -> void:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		errors.append("scene %s does not load" % path)
		return
	var instance: Node = packed.instantiate()
	if instance == null:
		errors.append("scene %s does not instantiate" % path)
		return
	audit_node_tree(instance, path.get_file())
	instance.free()


## Walks `root` and all its descendants.
func audit_node_tree(root: Node, where: String) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var node_where: String = (
			where if node == root else "%s:%s" % [where, root.get_path_to(node)]
		)
		audit_object(node, node_where)
		for child: Node in node.get_children(true):
			stack.append(child)


## Reads the sound hooks of one object (its script variables).
func audit_object(object: Object, where: String) -> void:
	for property: Dictionary in object.get_property_list():
		if int(property.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var prop_name: String = str(property.get("name", ""))
		var value: Variant = object.get(prop_name)
		var place: String = "%s.%s" % [where, prop_name]
		if prop_name.begins_with("sfxp_") and _is_text(value):
			_check_prefix(str(value), place)
		elif prop_name.begins_with("sfx_") and _is_text(value):
			if str(value) != "":
				check_group(str(value), place)
		elif TRIGGER_TABLES.has(prop_name) and value is Array:
			_check_triggers(value as Array, place)
		elif prop_name.ends_with("_groups") or prop_name.ends_with("_layers"):
			_check_collection(value, place, true)


## A hook names `group`: it must be a manifest group or have a fallback row.
func check_group(group: String, where: String) -> void:
	var places: PackedStringArray = referenced.get(group, PackedStringArray())
	places.append(where)
	referenced[group] = places  # packed arrays are values: store the grown copy back
	if not _is_known(group):
		errors.append("hook %s names unknown group '%s'" % [where, group])


## Referenced groups that cannot play, and manifest groups nobody references.
func audit_references() -> void:
	var names: PackedStringArray = PackedStringArray(referenced.keys())
	names.sort()
	for group: String in names:
		if _is_known(group) and not Sfx.is_playable(StringName(group)):
			var places: PackedStringArray = referenced[group]
			errors.append(
				"silent: group '%s' has no file on disk and no fallback (%s)" % [group, places[0]]
			)
	var groups: PackedStringArray = PackedStringArray(manifest_groups.keys())
	groups.sort()
	for group: String in groups:
		if not referenced.has(group):
			notes.append("no hook references group '%s'" % group)


func print_report() -> void:
	print("== Sfx audit ==")
	print(
		"manifest groups: %d, referenced groups: %d" % [manifest_groups.size(), referenced.size()]
	)
	print("missing files (%d): %s" % [missing_files.size(), ", ".join(missing_files)])
	for line: String in errors:
		print("[err]  " + line)
	for line: String in warnings:
		print("[warn] " + line)
	for line: String in notes:
		print("[note] " + line)
	print("== %d errors, %d warnings, %d notes ==" % [errors.size(), warnings.size(), notes.size()])


func _check_prefix(prefix: String, where: String) -> void:
	if prefix == "":
		return
	for surface: StringName in Ids.SURFACES:
		check_group(prefix + String(surface), where)


func _check_collection(value: Variant, where: String, top: bool) -> void:
	if value is Dictionary:
		var data: Dictionary = value as Dictionary
		for key: Variant in data.keys():
			if _is_text(key) and not (not top and NON_GROUP_KEYS.has(str(key))):
				check_group(str(key), where)
			_check_value(data[key], where, top)
	elif value is Array:
		for item: Variant in value as Array:
			_check_value(item, where, top)


func _check_value(item: Variant, where: String, top: bool) -> void:
	if _is_text(item):
		check_group(str(item), where)
	elif top and (item is Dictionary or item is Array):
		_check_collection(item, where, false)


func _check_triggers(rows: Array, where: String) -> void:
	for row: Variant in rows:
		if not (row is Dictionary):
			continue
		for key: String in TRIGGER_KEYS:
			var trigger: String = str((row as Dictionary).get(key, ""))
			if trigger.begins_with("sound:"):
				check_group(trigger.trim_prefix("sound:"), where)


func _is_known(group: String) -> bool:
	if Sfx.has_group(StringName(group)):
		return true
	var backend: SfxBackend = Sfx.get_backend()
	return backend != null and backend.get_fallback_groups().has(StringName(group))


func _is_text(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME
