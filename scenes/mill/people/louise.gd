class_name Louise
extends Node3D

const MODEL: PackedScene = preload("res://assets/models/meshy/personnages/villageoise.glb")
const RECORDINGS: String = "res://assets/voice/louise/%s.mp3"
const HEIGHT: float = 1.62
const NOTICES_FROM: float = 6.0
const VOICE: String = "louise"
const VOICE_CARRIES: float = 14.0
const CHEST: float = 1.2
const STROLL: float = 0.75
const WALK_CLIP: float = 1.41
const LINGERS: Vector2 = Vector2(9.0, 17.0)
const HAUNTS: Array[Vector2] = [Vector2(10.7, -6.0), Vector2(9.9, -4.2), Vector2(11.9, -4.4), Vector2(11.5, -5.9)]
const GAZES: Array[Vector3] = [Vector3(13.2, 1.6, -13.6), Vector3(-3.4, 4.5, -2.0), Vector3(8.6, 0.6, -5.0), Vector3(18.0, 1.5, 1.4)]
const WATCHES_FOR: float = 3.0
const BREATHES_BETWEEN_LINES: float = 0.45
const MOODS: Dictionary = {
	"startled": {"bow": -0.12, "hands": 1.25, "looks_away": 0.0},
	"amused": {"bow": -0.05, "hands": 1.0, "looks_away": 0.0},
	"dry": {"bow": 0.0, "hands": 0.75, "looks_away": 0.0},
	"tender": {"bow": 0.06, "hands": 0.6, "looks_away": 0.25},
	"wistful": {"bow": 0.05, "hands": 0.0, "looks_away": 0.7},
	"guarded": {"bow": 0.2, "hands": 0.0, "looks_away": 0.85},
	"moved": {"bow": 0.26, "hands": 0.0, "looks_away": 0.4},
}
const CALM: Dictionary = {"bow": 0.0, "hands": 0.0, "looks_away": 0.0}

var looks_at: Vector3
var speech: Node
var letter: LetterInHand
var may_wander: Callable = func() -> bool: return false

var _body: PaintedCharacter
var _still_to_say: PackedStringArray = []
var _mood: Dictionary = CALM
var _breath: float = 0.0
var _watches: Vector3 = Vector3.INF
var _watches_for: float = 0.0
var _spoken_for: float = 0.0
var _haunt: int = 0
var _lingers_for: float = LINGERS.x
var _is_strolling: bool = false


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
	_haunt = 0
	_is_strolling = false
	if _body != null:
		_body.face_at_once(facing - spot)


func live_beside(postman: Vector3, delta: float) -> void:
	_go_on_speaking(delta)
	if is_talking():
		_act_the_line(postman, delta)
		_sound_from_her_mouth()
	elif _watches_for > 0.0:
		_watches_for -= delta
		_rest()
		_body.look_toward(_watches)
	elif postman.distance_to(global_position) < NOTICES_FROM:
		_rest()
		_body.look_toward(postman)
	elif may_wander.call():
		_wander(delta)
	else:
		_rest()
		_body.look_ahead()
		_body.face(looks_at - global_position)


func watch(spot: Vector3) -> void:
	_watches = spot
	_watches_for = WATCHES_FOR


func say(lines: PackedStringArray) -> void:
	_still_to_say = lines.duplicate()
	_say_the_next_line()


func is_talking() -> bool:
	return not _still_to_say.is_empty() or speech.villager == VOICE and speech.is_speaking()


func hears(postman: Vector3) -> bool:
	return postman.distance_to(global_position) < VOICE_CARRIES


func _go_on_speaking(delta: float) -> void:
	if _still_to_say.is_empty() or speech.is_speaking():
		_breath = BREATHES_BETWEEN_LINES
		return
	_breath -= delta
	if _breath <= 0.0:
		_say_the_next_line()


func _say_the_next_line() -> void:
	var line: String = _still_to_say[0]
	_still_to_say.remove_at(0)
	_mood = MOODS[MillStory.acted[line]["mood"]]
	_spoken_for = 0.0
	speech.play_recording(load(RECORDINGS % line), VOICE)


func _act_the_line(postman: Vector3, delta: float) -> void:
	_spoken_for += delta
	_is_strolling = false
	_body.talk(delta)
	_body.bow_the_head(_mood["bow"])
	var hands: float = _mood["hands"]
	_body.take_pose(&"talk" if hands > 0.0 else &"stand", maxf(hands, 0.8))
	_body.face(postman - global_position)
	var is_looking_away: bool = fmod(_spoken_for, 2.8) < 2.8 * float(_mood["looks_away"])
	_body.look_toward(GAZES[0] if is_looking_away else postman)


func _rest() -> void:
	_is_strolling = false
	_body.take_pose(&"stand")
	_body.bow_the_head(0.0)


func _wander(delta: float) -> void:
	if _is_strolling:
		_stroll(delta)
		return
	_lingers_for -= delta
	_body.take_pose(&"stand", 0.8)
	_body.look_toward(GAZES[_haunt])
	_body.bow_the_head(0.14 if fmod(_lingers_for, 7.0) < 2.2 else 0.0)
	if _lingers_for <= 0.0:
		_haunt = (_haunt + 1) % HAUNTS.size()
		_lingers_for = randf_range(LINGERS.x, LINGERS.y)
		_is_strolling = true


func _stroll(delta: float) -> void:
	var way: Vector2 = HAUNTS[_haunt] - Vector2(position.x, position.z)
	var step: float = STROLL * delta
	if way.length() <= step:
		_is_strolling = false
		_body.face(GAZES[_haunt] - global_position)
		return
	var next: Vector2 = Vector2(position.x, position.z) + way.normalized() * step
	position = MillRelief.on_ground(next)
	_body.look_ahead()
	_body.bow_the_head(0.05)
	_body.face(Vector3(way.x, 0.0, way.y))
	_body.take_pose(&"walk", STROLL / WALK_CLIP)


func _sound_from_her_mouth() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var mouth: Vector3 = global_position + Vector3.UP * CHEST
	if not camera.is_position_behind(mouth):
		speech.heard_from(camera.unproject_position(mouth))
