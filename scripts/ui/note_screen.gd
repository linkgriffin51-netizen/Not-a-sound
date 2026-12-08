class_name NoteScreen
extends Control
## Note overlay for state `reading` (brief 9.4, level_art B6.5): the paused frame under 60 % Ink, the
## text on a tilted ui_paper panel that slides up 40 px and fades in over 0.2 s, a trailing signature
## on its own right-aligned line, note_03's crayon drawing with its caption. A tap anywhere closes it
## with ui_note_close (sound.md 11).

## Not in GameText: the close hint of level_art B6.5.
@export var hint_text: String = "tap to close"
@export var sfx_note_close: StringName = &"ui_note_close"
## The note whose text is a caption under the crayon drawing.
@export var drawing_note_id: StringName = &"note_03"
@export var slide_px: float = 40.0
@export var appear_s: float = 0.2
## A trailing " - Name" no longer than this is set apart as the signature.
@export var signature_max_chars: int = 24

var _note_id: StringName = &""
var _appear_t: float = 0.0
var _paper_base_y: float = 0.0

@onready var _close_area: Button = $CloseArea
@onready var _paper: Control = $Paper
@onready var _body: Label = $Paper/Body
@onready var _signature: Label = $Paper/Signature
@onready var _drawing: TextureRect = $Paper/Drawing
@onready var _caption: Label = $Paper/Caption
@onready var _hint: Label = $Hint


func _ready() -> void:
	_hint.text = hint_text
	_paper_base_y = _paper.position.y
	_close_area.pressed.connect(_on_close_pressed)


func _process(delta: float) -> void:
	if not visible:
		return
	_appear_t = minf(_appear_t + delta, appear_s)
	var k: float = _appear_t / maxf(appear_s, 0.001)
	_paper.modulate.a = k
	_paper.position.y = _paper_base_y + slide_px * (1.0 - k)


## Shows `text` for `note_id` (from Game.note_opened).
func open(note_id: StringName, text: String) -> void:
	_note_id = note_id
	var is_drawing: bool = note_id == drawing_note_id
	_drawing.visible = is_drawing
	_caption.visible = is_drawing
	_body.visible = not is_drawing
	_signature.visible = false
	if is_drawing:
		_caption.text = text
	else:
		var parts: PackedStringArray = split_signature(text)
		_body.text = parts[0]
		_signature.text = parts[1]
		_signature.visible = parts[1] != ""
	_appear_t = 0.0
	_paper.modulate.a = 0.0
	_paper.position.y = _paper_base_y + slide_px
	visible = true


func get_note_id() -> StringName:
	return _note_id


## [body, signature]: a trailing " - Name" (short) becomes the signature, else signature is "".
func split_signature(text: String) -> PackedStringArray:
	var at: int = text.rfind(" - ")
	if at < 0:
		return PackedStringArray([text, ""])
	var tail: String = text.substr(at + 1).strip_edges()
	if tail.length() > signature_max_chars:
		return PackedStringArray([text, ""])
	return PackedStringArray([text.substr(0, at).strip_edges(), tail])


func get_body_text() -> String:
	return _caption.text if _caption.visible else _body.text


func get_signature_text() -> String:
	return _signature.text if _signature.visible else ""


func get_close_button() -> Button:
	return _close_area


func _on_close_pressed() -> void:
	if Game.state != Ids.STATE_READING:
		return
	Sfx.play(sfx_note_close)
	Game.close_note()
