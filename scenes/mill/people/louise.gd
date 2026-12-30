class_name Louise
extends Node3D

const MODEL: PackedScene = preload("res://assets/models/meshy/personnages/villageoise.glb")
const HEIGHT: float = 1.62
const NOTICES_FROM: float = 6.0
const VOICE: String = "louise"
const VOICE_CARRIES: float = 14.0
const CHEST: float = 1.2

var looks_at_the_pond: Vector3
var speech: Node

var _body: PaintedCharacter


func _ready() -> void:
	_body = PaintedCharacter.named(MODEL, HEIGHT)
	add_child(_body)
	_body.take_pose(&"stand")
	_body.face_at_once(looks_at_the_pond - global_position)
	Solids.furniture(self, [Solids.post(0.32)])


func live_beside(postman: Vector3, delta: float) -> void:
	if is_talking():
		_body.talk(delta)
		_body.face(postman - global_position)
		_sound_from_her_mouth()
	elif postman.distance_to(global_position) < NOTICES_FROM:
		_body.look_toward(postman)
	else:
		_body.look_ahead()
		_body.face(looks_at_the_pond - global_position)


func say(lines: PackedStringArray) -> void:
	speech.villager = VOICE
	speech.speak(" ".join(lines))


func is_talking() -> bool:
	return speech != null and speech.villager == VOICE and speech.is_speaking()


func hears(postman: Vector3) -> bool:
	return postman.distance_to(global_position) < VOICE_CARRIES


func _sound_from_her_mouth() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var mouth: Vector3 = global_position + Vector3.UP * CHEST
	if not camera.is_position_behind(mouth):
		speech.heard_from(camera.unproject_position(mouth))
