class_name Pompon
extends Node3D

const MODEL: PackedScene = preload("res://assets/models/meshy/personnages/pompon.glb")
const HEIGHT: float = 0.78
const RUN_CLIP_SPEED: float = 3.0
const TROT_SPEED: float = 4.2
const STOP_SLACK: float = 0.5
const ARRIVAL_TOLERANCE: float = 0.05
const NEAR_RADIUS: float = 2.0
const CUDDLE_SECONDS: float = 5.6
const PURR_EVERY: float = 1.3
const HEAD_TILT: float = 0.3
const RUB_RADIUS: float = 0.62
const RUB_SPEED: float = 0.55
const RUB_LEAN: float = 0.2
const LEFT_BEHIND: float = 1.6
const COMPANY_SECONDS: float = 25.0
const FOLLOW_DISTANCE: float = 1.8
const STROLL_SPEED: float = 0.8
const STROLL_RADIUS: float = 3.2
const SHORTEST_STROLL: float = 1.2
const NAP_SECONDS: Vector2 = Vector2(4.0, 11.0)
const EYES: float = 0.4

var trotting: bool = false
var tilted: bool = false
var is_water: Callable = func(_spot: Vector2) -> bool: return false

var _company_left: float = 0.0
var _nap_left: float = NAP_SECONDS.x
var _corner: Vector3
var _goal: Vector3
var _whims: RandomNumberGenerator = RandomNumberGenerator.new()
var _cuddle_left: float = 0.0
var _next_purr: float = 0.0
var _character: PaintedCharacter
var _cuddle: CatCuddle


func _ready() -> void:
	_character = PaintedCharacter.named(MODEL, HEIGHT)
	_character.name = "Character"
	add_child(_character)
	_cuddle = CatCuddle.of(_character.skeleton())
	_settle_here()
	_wait()


func _process(delta: float) -> void:
	if is_purring():
		_purr_along(delta)
	_character.rotation.z = lerpf(_character.rotation.z, _leaning(), minf(1.0, delta * CatCuddle.EASE_RATE))


func live_beside(postman: Vector3, delta: float) -> void:
	if is_purring():
		rub_against(postman, delta)
	elif is_keeping_company():
		_company_left -= delta
		trot_toward(postman, FOLLOW_DISTANCE, delta)
		if not is_keeping_company():
			_settle_here()
	else:
		_stroll(delta)


func wait_at(door: Vector3, keep: float, delta: float) -> void:
	if is_keeping_company() and not is_purring():
		trot_toward(door, keep, delta)


func is_keeping_company() -> bool:
	return _company_left > 0.0


func trot_toward(goal: Vector3, keep: float, delta: float) -> void:
	var gap: Vector3 = Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var stop_at: float = keep + (ARRIVAL_TOLERANCE if trotting else STOP_SLACK)
	if gap.length() <= stop_at:
		_wait()
		return
	var heading: Vector3 = gap.normalized()
	var next: Vector3 = global_position + heading * minf(TROT_SPEED * delta, gap.length() - keep)
	if is_water.call(Vector2(next.x, next.z)):
		_wait()
		return
	global_position = VillageRelief.on_walkway(next)
	_trot(heading, TROT_SPEED)


func rub_against(postman: Vector3, delta: float) -> void:
	var from_him: Vector3 = Vector3(global_position.x - postman.x, 0.0, global_position.z - postman.z)
	if from_him.length() > LEFT_BEHIND:
		trot_toward(postman, RUB_RADIUS, delta)
		return
	var around: Vector3 = from_him.rotated(Vector3.UP, RUB_SPEED * delta / RUB_RADIUS).normalized()
	var distance: float = move_toward(from_him.length(), RUB_RADIUS, RUB_SPEED * delta)
	var closer: Vector3 = Vector3(postman.x, global_position.y, postman.z) + around * distance
	_trot(closer - global_position, RUB_SPEED)
	global_position = VillageRelief.on_walkway(closer)
	trotting = false


func is_near(ground: Vector3) -> bool:
	var to_cat: Vector3 = global_position - ground
	return Vector2(to_cat.x, to_cat.z).length() <= NEAR_RADIUS


func purr() -> void:
	if not is_purring():
		_sound_the_purr()
	_cuddle_left = CUDDLE_SECONDS
	_company_left = COMPANY_SECONDS
	_cuddle.cuddling = true


func is_purring() -> bool:
	return _cuddle_left > 0.0


func cuddle() -> CatCuddle:
	return _cuddle


func tilt_head() -> void:
	tilted = true


func character() -> PaintedCharacter:
	return _character


func _settle_here() -> void:
	_corner = global_position
	_goal = global_position
	tilted = false


func _stroll(delta: float) -> void:
	var gap: Vector3 = Vector3(_goal.x - global_position.x, 0.0, _goal.z - global_position.z)
	if gap.length() > ARRIVAL_TOLERANCE:
		global_position = VillageRelief.on_walkway(global_position + gap.limit_length(STROLL_SPEED * delta))
		_trot(gap, STROLL_SPEED)
		trotting = false
		return
	_wait()
	_nap_left -= delta
	if _nap_left <= 0.0:
		_nap_left = _whims.randf_range(NAP_SECONDS.x, NAP_SECONDS.y)
		_goal = _somewhere_close()


func _somewhere_close() -> Vector3:
	var away: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, _whims.randf() * TAU) * _whims.randf_range(SHORTEST_STROLL, STROLL_RADIUS)
	var spot: Vector3 = _corner + away
	return spot if _is_free_to_walk_to(spot) else _goal


func _is_free_to_walk_to(spot: Vector3) -> bool:
	if is_water.call(Vector2(spot.x, spot.z)):
		return false
	var there: Vector3 = VillageRelief.on_walkway(Vector3(spot.x, 0.0, spot.z)) + Vector3.UP * EYES
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * EYES, there)
	return get_world_3d().direct_space_state.intersect_ray(look).is_empty()


func _purr_along(delta: float) -> void:
	_cuddle_left = maxf(0.0, _cuddle_left - delta)
	_next_purr -= delta
	if not is_purring():
		_cuddle.cuddling = false
		tilted = false
		_wait()
	elif _next_purr <= 0.0:
		_sound_the_purr()


func _sound_the_purr() -> void:
	_next_purr = PURR_EVERY
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", &"purr")


func _leaning() -> float:
	if is_purring():
		return RUB_LEAN
	return HEAD_TILT if tilted else 0.0


func _wait() -> void:
	trotting = false
	_character.take_pose(&"stand")


func _trot(heading: Vector3, pace: float) -> void:
	trotting = true
	_character.face(heading)
	_character.take_pose(&"run", pace / RUN_CLIP_SPEED)
