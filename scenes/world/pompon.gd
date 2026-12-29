class_name Pompon
extends Node3D

const MODEL: PackedScene = preload("res://assets/models/meshy/personnages/pompon.glb")
const HEIGHT: float = 0.78
const RUN_CLIP_SPEED: float = 3.0
const TROT_SPEED: float = 4.2
const STOP_SLACK: float = 0.5
const ARRIVAL_TOLERANCE: float = 0.05
const NEAR_RADIUS: float = 2.0
const PURR_SECONDS: float = 1.2
const PURR_SWAY: float = 0.12
const PURR_SWAY_RATE: float = 9.0
const HEAD_TILT: float = 0.3

var trotting: bool = false
var tilted: bool = false

var _purr_left: float = 0.0
var _time: float = 0.0
var _character: PaintedCharacter


func _ready() -> void:
	_character = PaintedCharacter.named(MODEL, HEIGHT)
	_character.name = "Character"
	add_child(_character)
	_wait()


func _process(delta: float) -> void:
	_time += delta
	var was_purring: bool = is_purring()
	_purr_left = maxf(0.0, _purr_left - delta)
	if was_purring and not is_purring():
		tilted = false
	_character.rotation.z = (HEAD_TILT if tilted else 0.0) + (sin(_time * PURR_SWAY_RATE) * PURR_SWAY if is_purring() else 0.0)


func trot_toward(goal: Vector3, keep: float, delta: float) -> void:
	var gap: Vector3 = Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var stop_at: float = keep + (ARRIVAL_TOLERANCE if trotting else STOP_SLACK)
	if gap.length() <= stop_at:
		_wait()
		return
	var heading: Vector3 = gap.normalized()
	global_position += heading * minf(TROT_SPEED * delta, gap.length() - keep)
	_trot(heading)


func is_near(ground: Vector3) -> bool:
	var to_cat: Vector3 = global_position - ground
	return Vector2(to_cat.x, to_cat.z).length() <= NEAR_RADIUS


func purr() -> void:
	_purr_left = PURR_SECONDS
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", &"purr")


func is_purring() -> bool:
	return _purr_left > 0.0


func tilt_head() -> void:
	tilted = true


func character() -> PaintedCharacter:
	return _character


func _wait() -> void:
	trotting = false
	_character.take_pose(&"stand")


func _trot(heading: Vector3) -> void:
	trotting = true
	_character.face(heading)
	_character.take_pose(&"run", TROT_SPEED / RUN_CLIP_SPEED)
