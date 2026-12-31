class_name PauseCard
extends CanvasLayer

signal continue_requested
signal map_requested
signal album_requested
signal stamps_requested
signal title_requested

const LINES_PATH: String = "res://data/round.json"
const FONT_SIZE: int = 44

var speaker: Callable = _speak_with_speech
var sound: Node = null
var shows_the_keepsakes: bool = false

var _volume_line: String = ""

@onready var _continue: WordLabel = %Continue
@onready var _map: WordLabel = %Map
@onready var _album: WordLabel = %Album
@onready var _stamps: WordLabel = %Stamps
@onready var _volume: WordLabel = %Volume
@onready var _title: WordLabel = %Title


func _ready() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))["lines"]
	_volume_line = lines["pause_volume"]
	_volume.spoken_text = _volume_line
	for choice: Array in [
		[_continue, "pause_continue", continue_requested], [_map, "keepsakes_map", map_requested], [_album, "keepsakes_album", album_requested],
		[_stamps, "keepsakes_stamps", stamps_requested], [_title, "pause_title", title_requested],
	]:
		(choice[0] as WordLabel).text = lines[choice[1]]
		(choice[0] as WordLabel).gui_input.connect(_on_button_input.bind(choice[2]))
	for keepsake: WordLabel in [_map, _album, _stamps]:
		keepsake.visible = shows_the_keepsakes
	for label: WordLabel in [_continue, _map, _album, _stamps, _volume, _title]:
		label.set_font_size(FONT_SIZE)
		label.focus_mode = Control.FOCUS_ALL
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.focus_entered.connect(func() -> void: speaker.call(label.read_text()))
	_volume.gui_input.connect(_on_volume_input)
	_refresh_volume()


func open() -> void:
	get_tree().paused = true
	visible = true
	_continue.grab_focus()


func close() -> void:
	get_tree().paused = false


func continue_button() -> WordLabel:
	return _continue


func map_button() -> WordLabel:
	return _map


func album_button() -> WordLabel:
	return _album


func stamps_button() -> WordLabel:
	return _stamps


func volume_button() -> WordLabel:
	return _volume


func title_button() -> WordLabel:
	return _title


func volume_level() -> int:
	return AudioMix.level_of(float(_sound().get(&"sfx_volume"))) if _sound() != null else 0


func change_volume(steps: int) -> void:
	var target: Node = _sound()
	if target == null:
		return
	var level: int = clampi(volume_level() + steps, 0, AudioMix.LEVELS)
	target.call(&"set_music_volume", AudioMix.music_for_level(level))
	target.call(&"set_sfx_volume", AudioMix.sfx_for_level(level))
	_refresh_volume()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"cancel")):
		get_viewport().set_input_as_handled()
		continue_requested.emit()


func _on_button_input(event: InputEvent, pressed_signal: Signal) -> void:
	if _is_pressed(event):
		get_viewport().set_input_as_handled()
		pressed_signal.emit()


func _on_volume_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left"):
		change_volume(-1)
	elif event.is_action_pressed(&"ui_right"):
		change_volume(1)
	elif _is_pressed(event):
		change_volume(1 if volume_level() < AudioMix.LEVELS else -AudioMix.LEVELS)
	else:
		return
	get_viewport().set_input_as_handled()


func _refresh_volume() -> void:
	_volume.text = "%s : %d" % [_volume_line, volume_level()]


func _sound() -> Node:
	return sound if sound != null else get_node_or_null(^"/root/Sound")


static func _is_pressed(event: InputEvent) -> bool:
	return MillScene.is_click(event) or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
