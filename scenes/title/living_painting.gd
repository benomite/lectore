class_name LivingPainting
extends RefCounted

const BESIDE_THE_WORDS: float = -3.4

var place: Control

var _view: SubViewport


static func of(shown: Control, view: SubViewport) -> LivingPainting:
	var painting: LivingPainting = LivingPainting.new()
	painting.place = shown
	painting._view = view
	return painting


func is_out() -> bool:
	return place.visible


func put_away() -> void:
	place.visible = false
	place.process_mode = Node.PROCESS_MODE_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func bring_out() -> void:
	place.visible = true
	place.process_mode = Node.PROCESS_MODE_INHERIT
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func stand_beside_the_words() -> void:
	_view.get_camera_3d().h_offset = BESIDE_THE_WORDS


func fill_the_screen(seconds: float) -> void:
	var camera: Camera3D = _view.get_camera_3d()
	if seconds <= 0.0:
		camera.h_offset = 0.0
	else:
		camera.create_tween().tween_property(camera, "h_offset", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
