extends Node
## Writes every PNG of the game (tech.md section 8; level_art.md B1.2 and B6.7): 55 world textures into
## res://assets/textures/, 18 icons into res://assets/ui/icons/ and ui_vignette, the three hiding masks and
## ui_paper into res://assets/ui/overlays/. One function per texture; each one gets a RandomNumberGenerator
## seeded from its own name, so every run writes byte-identical files and one texture can change without
## touching the others. The game never runs this; the PNGs (and the .import files Godot makes) are committed.
## Run headless: godot --headless --path projects/not-a-sound res://scenes/tools/build_textures.tscn
## then run --import once so Godot imports new or changed PNGs.

const TEX_DIR: String = "res://assets/textures/"
const ICON_DIR: String = "res://assets/ui/icons/"
const OVERLAY_DIR: String = "res://assets/ui/overlays/"
const SURFACES: GDScript = preload("res://scripts/tools/texture_recipes_surfaces.gd")
const PROPS: GDScript = preload("res://scripts/tools/texture_recipes_props.gd")
const UI: GDScript = preload("res://scripts/tools/texture_recipes_ui.gd")

var _errors: int = 0
var _written: int = 0


func _ready() -> void:
	build_all()
	print("build_textures: %d PNG files written, %d errors" % [_written, _errors])
	get_tree().quit(0 if _errors == 0 else 1)


## Every texture: [directory, name, size, recipe object]. The recipe object has one method per texture,
## named as the texture, that takes the seeded RNG and returns the Image.
func get_jobs() -> Array[Array]:
	var w: String = TEX_DIR
	var i: String = ICON_DIR
	var o: String = OVERLAY_DIR
	var surfaces: RefCounted = SURFACES.new()
	var props: RefCounted = PROPS.new()
	var ui: RefCounted = UI.new()
	return [
		[w, "floor_wood", Vector2i(64, 64), surfaces],
		[w, "floor_wood_creaky", Vector2i(64, 64), surfaces],
		[w, "floor_tile", Vector2i(64, 64), surfaces],
		[w, "floor_carpet", Vector2i(64, 64), surfaces],
		[w, "rug_pattern", Vector2i(64, 64), surfaces],
		[w, "floor_concrete", Vector2i(64, 64), surfaces],
		[w, "stairs_wood", Vector2i(64, 32), surfaces],
		[w, "wall_plaster", Vector2i(64, 64), surfaces],
		[w, "wall_wallpaper_a", Vector2i(64, 64), surfaces],
		[w, "wall_wallpaper_b", Vector2i(64, 64), surfaces],
		[w, "wall_tile", Vector2i(64, 64), surfaces],
		[w, "wall_brick", Vector2i(64, 64), surfaces],
		[w, "wall_wood_panel", Vector2i(64, 64), surfaces],
		[w, "ceiling_plaster", Vector2i(64, 64), surfaces],
		[w, "ceiling_lath", Vector2i(32, 32), surfaces],
		[w, "ceiling_joists", Vector2i(64, 64), surfaces],
		[w, "trim_wood", Vector2i(32, 32), surfaces],
		[w, "door_panel", Vector2i(32, 64), surfaces],
		[w, "door_cellar", Vector2i(64, 64), surfaces],
		[w, "door_front", Vector2i(32, 64), surfaces],
		[w, "wood_board", Vector2i(64, 16), surfaces],
		[w, "closet_slats", Vector2i(32, 64), surfaces],
		[w, "metal_locker", Vector2i(32, 64), surfaces],
		[w, "metal_rust", Vector2i(32, 32), surfaces],
		[w, "appliance_white", Vector2i(32, 32), surfaces],
		[w, "kitchen_cabinet", Vector2i(32, 32), surfaces],
		[w, "fabric_bed", Vector2i(32, 32), surfaces],
		[w, "fabric_blanket", Vector2i(32, 32), surfaces],
		[w, "fabric_sofa", Vector2i(32, 32), surfaces],
		[w, "fabric_curtain", Vector2i(32, 32), surfaces],
		[w, "books", Vector2i(64, 32), props],
		[w, "label_tins", Vector2i(32, 32), props],
		[w, "tool_wall", Vector2i(64, 32), props],
		[w, "picture_frames", Vector2i(64, 64), props],
		[w, "mirror_cracked", Vector2i(32, 32), props],
		[w, "crayon_drawing", Vector2i(64, 48), props],
		[w, "paper_note", Vector2i(32, 32), props],
		[w, "piggy_bank", Vector2i(32, 32), props],
		[w, "furnace_grate", Vector2i(32, 32), props],
		[w, "light_switch", Vector2i(16, 16), props],
		[w, "window_glass", Vector2i(32, 32), props],
		[w, "backdrop_yard", Vector2i(64, 48), props],
		[w, "backdrop_road", Vector2i(128, 64), props],
		[w, "rain_streak", Vector2i(16, 64), props],
		[w, "decal_atlas", Vector2i(128, 64), props],
		[w, "cobweb", Vector2i(32, 32), props],
		[w, "debris_glass", Vector2i(64, 64), props],
		[w, "debris_plaster", Vector2i(64, 64), props],
		[w, "debris_splinters", Vector2i(64, 64), props],
		[w, "pickup_atlas", Vector2i(32, 32), props],
		[w, "stalker_skin", Vector2i(32, 32), props],
		[w, "stalker_face", Vector2i(32, 32), props],
		[w, "viewmodel_atlas", Vector2i(64, 32), props],
		[w, "muzzle_flash", Vector2i(32, 32), props],
		[w, "flashlight_cookie", Vector2i(64, 64), props],
		[i, "ui_icon_hand", Vector2i(64, 64), ui],
		[i, "ui_icon_door", Vector2i(64, 64), ui],
		[i, "ui_icon_page", Vector2i(64, 64), ui],
		[i, "ui_icon_hide", Vector2i(64, 64), ui],
		[i, "ui_icon_fire", Vector2i(64, 64), ui],
		[i, "ui_icon_reload", Vector2i(64, 64), ui],
		[i, "ui_icon_crouch", Vector2i(64, 64), ui],
		[i, "ui_icon_sprint", Vector2i(64, 64), ui],
		[i, "ui_icon_flashlight", Vector2i(64, 64), ui],
		[i, "ui_icon_pistol", Vector2i(64, 64), ui],
		[i, "ui_icon_pause", Vector2i(64, 64), ui],
		[i, "ui_icon_peek", Vector2i(64, 64), ui],
		[i, "ui_icon_breath", Vector2i(64, 64), ui],
		[i, "ui_icon_exit", Vector2i(64, 64), ui],
		[i, "ui_icon_headphones", Vector2i(64, 64), ui],
		[i, "ui_icon_key_study", Vector2i(64, 64), ui],
		[i, "ui_icon_key_front_door", Vector2i(64, 64), ui],
		[i, "ui_icon_crowbar", Vector2i(64, 64), ui],
		[o, "ui_vignette", Vector2i(320, 180), ui],
		[o, "ui_paper", Vector2i(96, 96), ui],
		[o, "ui_slats_closet", Vector2i(320, 180), ui],
		[o, "ui_slats_locker", Vector2i(320, 180), ui],
		[o, "ui_underbed", Vector2i(320, 180), ui],
	]


func build_all() -> void:
	for dir: String in [TEX_DIR, ICON_DIR, OVERLAY_DIR]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for job: Array in get_jobs():
		var name_id: String = job[1]
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = name_id.hash()
		var img: Image = (job[3] as Object).call(name_id, rng)
		if img == null or img.get_size() != job[2]:
			push_error("build_textures: %s has the wrong size" % name_id)
			_errors += 1
			continue
		if img.detect_alpha() == Image.ALPHA_NONE:
			img.convert(Image.FORMAT_RGB8)
		var path: String = "%s%s.png" % [job[0], name_id]
		if img.save_png(path) != OK:
			push_error("build_textures: could not write %s" % path)
			_errors += 1
			continue
		_written += 1
