class_name AnswerGate
extends Node

const SETTLE_MS: int = 500
const CONFIRM_ACTIONS: Array[StringName] = [&"interact", &"ui_accept"]
const POINT_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_forward", &"move_back",
	&"ui_left", &"ui_right", &"ui_up", &"ui_down",
]

var _opens_at_ms: int = 0
var _pointed: bool = false


func close_until_pointed() -> void:
	_pointed = false
	_opens_at_ms = Time.get_ticks_msec() + SETTLE_MS


func refuses(event: InputEvent) -> bool:
	if _is_pointing(event):
		_pointed = true
		return false
	if not _is_confirmation(event):
		return false
	return not _pointed or Time.get_ticks_msec() < _opens_at_ms


func _input(event: InputEvent) -> void:
	if refuses(event):
		get_viewport().set_input_as_handled()


func _is_pointing(event: InputEvent) -> bool:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		return true
	for action: StringName in POINT_ACTIONS:
		if event.is_action_pressed(action):
			return true
	return false


func _is_confirmation(event: InputEvent) -> bool:
	for action: StringName in CONFIRM_ACTIONS:
		if event.is_action(action):
			return true
	return false
