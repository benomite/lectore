class_name Louise
extends Node3D

const MODEL: PackedScene = preload("res://assets/models/meshy/personnages/villageoise.glb")
const HEIGHT: float = 1.62
const NOTICES_FROM: float = 6.0
const VOICE: String = "louise"
const VOICE_CARRIES: float = 14.0
const CHEST: float = 1.2

var looks_at: Vector3
var speech: Node
var letter: LetterInHand

var _body: PaintedCharacter
var _still_to_say: PackedStringArray = []


func _ready() -> void:
	_body = PaintedCharacter.named(MODEL, HEIGHT)
	add_child(_body)
	_body.take_pose(&"stand")
	letter = LetterInHand.held_by(_body)
	_body.face_at_once(looks_at - global_position)
	Solids.furniture(self, [Solids.post(0.32)])


func stand_at(spot: Vector3, facing: Vector3) -> void:
	position = spot
	looks_at = facing
	if _body != null:
		_body.face_at_once(facing - spot)


func live_beside(postman: Vector3, delta: float) -> void:
	if not _still_to_say.is_empty() and not speech.is_speaking():
		_say_the_next_line()
	if is_talking():
		_body.talk(delta)
		_body.face(postman - global_position)
		_sound_from_her_mouth()
	elif postman.distance_to(global_position) < NOTICES_FROM:
		_body.look_toward(postman)
	else:
		_body.look_ahead()
		_body.face(looks_at - global_position)


func say(lines: PackedStringArray) -> void:
	_still_to_say = lines.duplicate()
	_say_the_next_line()


func _say_the_next_line() -> void:
	speech.villager = VOICE
	speech.speak(_still_to_say[0])
	_still_to_say.remove_at(0)


func is_talking() -> bool:
	return not _still_to_say.is_empty() or speech.villager == VOICE and speech.is_speaking()


func hears(postman: Vector3) -> bool:
	return postman.distance_to(global_position) < VOICE_CARRIES


func _sound_from_her_mouth() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var mouth: Vector3 = global_position + Vector3.UP * CHEST
	if not camera.is_position_behind(mouth):
		speech.heard_from(camera.unproject_position(mouth))
