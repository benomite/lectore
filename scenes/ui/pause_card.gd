class_name PauseCard
extends CanvasLayer

signal continue_requested
signal title_requested

const LINES_PATH: String = "res://data/round.json"
const FONT_SIZE: int = 64

var speaker: Callable = _speak_with_speech
var sound: Node = null

var _volume_line: String = ""

@onready var _continue: WordLabel = %Continue
@onready var _volume: WordLabel = %Volume
@onready var _title: WordLabel = %Title


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	var lines: Dictionary = data.get("lines", {}) if data is Dictionary else {}
	_volume_line = str(lines.get("pause_volume", ""))
	_continue.text = str(lines.get("pause_continue", ""))
	_title.text = str(lines.get("pause_title", ""))
	_volume.spoken_text = _volume_line
	for label: WordLabel in [_continue, _volume, _title]:
		label.set_font_size(FONT_SIZE)
		label.focus_mode = Control.FOCUS_ALL
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.focus_entered.connect(func() -> void: speaker.call(label.read_text()))
	_continue.gui_input.connect(_on_button_input.bind(continue_requested))
	_title.gui_input.connect(_on_button_input.bind(title_requested))
	_volume.gui_input.connect(_on_volume_input)
	_refresh_volume()


func open() -> void:
	get_tree().paused = true
	_continue.grab_focus()


func close() -> void:
	get_tree().paused = false


func continue_button() -> WordLabel:
	return _continue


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
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"cancel"):
		get_viewport().set_input_as_handled()
		continue_requested.emit()


func _on_button_input(event: InputEvent, pressed_signal: Signal) -> void:
	if _is_click(event) or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		pressed_signal.emit()


func _on_volume_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left"):
		change_volume(-1)
	elif event.is_action_pressed(&"ui_right"):
		change_volume(1)
	elif _is_click(event) or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		change_volume(1 if volume_level() < AudioMix.LEVELS else -AudioMix.LEVELS)
	else:
		return
	get_viewport().set_input_as_handled()


func _refresh_volume() -> void:
	_volume.text = "%s : %d" % [_volume_line, volume_level()]


func _sound() -> Node:
	return sound if sound != null else get_node_or_null(^"/root/Sound")


static func _is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
