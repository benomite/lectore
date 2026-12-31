class_name LivingPainting
extends Control

const BESIDE_THE_WORDS: float = -3.4

var camera: Camera3D


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func put_away() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func bring_out() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	camera.h_offset = BESIDE_THE_WORDS


func set_out(seconds: float) -> void:
	create_tween().tween_property(camera, "h_offset", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
