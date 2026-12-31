class_name Postman
extends CharacterBody3D
## Le facteur : le stick gauche (ou ZQSD / flèches) le fait marcher, dans le sens de l'écran.
## Xbox, Switch Pro et DualSense : voir InputHints. À pied il court, à vélo il pédale assis, dans
## l'eau il patauge puis nage ; il s'assoit sur un banc et se lève dès qu'on repart.

signal splashed
signal rippled(spot: Vector3)
signal arrived

const STRIDE: float = 1.1
const BIKE_SPEED_FACTOR: float = 2.0
const SWIM_SPEED_FACTOR: float = 0.65
const RIDER_LIFT: float = 0.42
const SEAT_LIFT: float = 0.25
const WADE_SPEED_FACTOR: float = 0.8
const SWIMS_FROM_DEPTH: float = 0.75
const STANDS_UP_AT_DEPTH: float = 0.6
const SWIMMING_SINK: float = 0.46
const FLOATING_SINK: float = 1.02
const SINKING_SPEED: float = 2.4
const RIPPLES_EVERY: float = 0.32
const LAZY_RIPPLES_EVERY: float = 1.3
const LOOKS_AHEAD_AT: float = 1.6
const STANDS_CALMLY: float = 0.22
const BEND_START: float = 0.6
const BEND_SECONDS: float = 1.9
const HEAD: String = "mixamorig_Head"
const CAP_ABOVE_THE_HEAD: Vector3 = Vector3(0.0, 0.34, 0.06)
const RISE_FROM_SEAT_PUSH: float = 0.4
const HIGHEST_STEP: float = 0.6
const CLOSE_ENOUGH: float = 0.06

@export var speed: float = 3.5
## Faux quand un autre que le joueur le guide (scène, test) : `walk_direction` est alors fixée de dehors.
@export var controlled: bool = true

## Direction de marche au sol (longueur ≤ 1).
var walk_direction: Vector3 = Vector3.ZERO
var walk_height: Callable = Callable()
var water_depth: Callable = Callable()

## Monté sur son vélo : plus vite, avec la sonnette. Il en descend devant une porte pour livrer.
var on_bike: bool = false:
	set(value):
		on_bike = value
		_settle_figure()

var swimming: bool = false
var seated: bool = false
var wading: bool = false

var _walked: float = 0.0
var _bike: Bike
var _standing_height: float
var _stood_at: Vector3
var _bending_left: float = 0.0
var _next_ripple: float = 0.0
var _load: ParcelLoad = ParcelLoad.new()
var _arms: CarryingArms
var _gait: Gait = Gait.new()
var _strolls_to: Vector3 = Vector3.INF
var _stroll_pace: float = 0.0

@onready var _character: PaintedCharacter = $Model as PaintedCharacter


func _ready() -> void:
	_standing_height = _character.figure.position.y
	_character.calm_down(&"stand", LOOKS_AHEAD_AT, STANDS_CALMLY)
	_bike = Bike.new()
	_character.add_child(_bike)
	_load.name = "Load"
	_character.add_child(_load)
	_arms = CarryingArms.around(_load, _character.skeleton())
	_settle_figure()


func character() -> PaintedCharacter:
	return _character


func bike() -> Bike:
	return _bike


func parcels() -> ParcelLoad:
	return _load


func is_riding() -> bool:
	return on_bike and not swimming and not seated


func current_speed() -> float:
	if swimming:
		return speed * SWIM_SPEED_FACTOR
	if wading:
		return speed * WADE_SPEED_FACTOR
	return speed * (BIKE_SPEED_FACTOR if is_riding() else 1.0)


## La sonnette : seulement à vélo.
func ring_bell() -> bool:
	if not is_riding():
		return false
	_play_sfx(&"bell")
	return true


func sit_on(seat: Transform3D) -> void:
	_stood_at = global_position
	seated = true
	velocity = Vector3.ZERO
	global_position = seat.origin
	_character.face_at_once(seat.basis.z)
	_settle_figure()


func stand_up() -> void:
	if seated:
		seated = false
		global_position = _stood_at
		_settle_figure()


func turn_to(spot: Vector3) -> void:
	_character.face(spot - global_position)


func stroll_to(spot: Vector3, share_of_speed: float) -> void:
	_strolls_to = spot
	_stroll_pace = speed * share_of_speed


func pass_to(offset: Vector3) -> void:
	global_position += offset


func bend_down() -> void:
	if not swimming and not seated:
		_bending_left = BEND_SECONDS


func straighten_up() -> void:
	_bending_left = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if controlled and event.is_action_pressed(&"bell") and ring_bell():
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var view_basis: Basis = camera.global_basis if camera != null else Basis.IDENTITY
	if controlled:
		walk_direction = screen_to_ground(input_vector(), view_basis)
	var direction: Vector3 = Vector3(walk_direction.x, 0.0, walk_direction.z).limit_length(1.0)
	_hold_the_parcels(delta)
	if _strolls_to != Vector3.INF:
		_stroll(delta)
		return
	if seated and direction.length() < RISE_FROM_SEAT_PUSH:
		return
	stand_up()
	var moving: bool = direction.length_squared() > 0.01
	_bending_left = 0.0 if moving else maxf(0.0, _bending_left - delta)
	velocity = _paced(direction, moving, delta)
	var before: Vector3 = global_position
	move_and_slide()
	_gait.is_held_back_to(get_real_velocity().length())
	_stay_away_from_the_cliff(before)
	_follow_the_ground(delta, moving)
	_take_pose(moving)
	if moving:
		_character.face(direction)
		_count_steps(get_real_velocity().length() * delta)
	else:
		_walked = STRIDE * 0.5


func _paced(direction: Vector3, moving: bool, delta: float) -> Vector3:
	if swimming or is_riding():
		_gait.pace = current_speed() if moving else 0.0
		_character.lean_by(Vector2.ZERO)
		return direction * current_speed()
	var turning: float = angle_difference(_character.rotation.y, atan2(direction.x, direction.z)) if moving else 0.0
	_gait.advance(direction.length() if moving else 0.0, current_speed(), turning, delta)
	_character.lean_by(_gait.lean)
	return (direction if moving else velocity).normalized() * _gait.pace


func _stroll(delta: float) -> void:
	var way: Vector3 = Vector3(_strolls_to.x - global_position.x, 0.0, _strolls_to.z - global_position.z)
	_gait.pace = _stroll_pace
	var step: float = _stroll_pace * delta
	if way.length() <= maxf(step, CLOSE_ENOUGH):
		_strolls_to = Vector3.INF
		_gait.pace = 0.0
		arrived.emit()
		return
	global_position += way.normalized() * step
	_follow_the_ground(delta, true)
	_character.face(way)
	_character.stride(_gait.clip(), _gait.clip_pace())
	_count_steps(step)


func _stay_away_from_the_cliff(before: Vector3) -> void:
	if not walk_height.is_valid():
		return
	var after: Vector3 = global_position
	for spot: Vector3 in [after, Vector3(after.x, after.y, before.z), Vector3(before.x, after.y, after.z)]:
		if absf(_footing_at(spot) - _footing_at(before)) < HIGHEST_STEP:
			global_position = spot
			return
	global_position = before


func _footing_at(spot: Vector3) -> float:
	var flat: Vector2 = Vector2(spot.x, spot.z)
	return walk_height.call(flat) + water_depth.call(flat)


func _hold_the_parcels(delta: float) -> void:
	_arms.carrying = not _load.is_empty() and not swimming and not is_riding()
	if swimming:
		_load.rest_at(_top_of_the_cap())
	else:
		_load.rest_at(ParcelLoad.ON_THE_BIKE if is_riding() else ParcelLoad.AGAINST_THE_BELLY)
	_load.settle(delta)


func _top_of_the_cap() -> Vector3:
	var skeleton: Skeleton3D = _character.skeleton()
	var head: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(HEAD)).origin
	return _character.to_local(skeleton.to_global(head)) + CAP_ABOVE_THE_HEAD


func _count_steps(travelled: float) -> void:
	_walked += travelled
	_bike.roll(travelled)
	if _walked >= STRIDE:
		_walked = 0.0
		_play_sfx(&"stroke" if swimming else &"step")


func _follow_the_ground(delta: float, moving: bool) -> void:
	if not walk_height.is_valid():
		return
	var spot: Vector2 = Vector2(global_position.x, global_position.z)
	var ground: float = walk_height.call(spot)
	var depth: float = water_depth.call(spot)
	_get_wet(depth)
	if swimming:
		var sink: float = SWIMMING_SINK if moving else FLOATING_SINK
		global_position.y = move_toward(global_position.y, ground + depth - sink, SINKING_SPEED * delta)
	else:
		global_position.y = ground
	if swimming or wading:
		_ripple_the_water(delta, ground + depth, moving)


func _get_wet(depth: float) -> void:
	var was_dry: bool = not swimming and not wading
	var swims: bool = depth > (STANDS_UP_AT_DEPTH if swimming else SWIMS_FROM_DEPTH)
	wading = depth > 0.0 and not swims
	if swims != swimming:
		swimming = swims
		_settle_figure()
	if was_dry and (swimming or wading):
		_play_sfx(&"splash")
		splashed.emit()


func _ripple_the_water(delta: float, surface: float, moving: bool) -> void:
	_next_ripple -= delta
	if _next_ripple <= 0.0:
		_next_ripple = RIPPLES_EVERY if moving else LAZY_RIPPLES_EVERY
		rippled.emit(Vector3(global_position.x, surface, global_position.z))


func _settle_figure() -> void:
	if _bike != null:
		_bike.visible = is_riding()
		_character.figure.position.y = _standing_height + _lift_of_the_seat()
		_take_pose(false)


func _lift_of_the_seat() -> float:
	if seated:
		return SEAT_LIFT
	return RIDER_LIFT if is_riding() else 0.0


func _take_pose(moving: bool) -> void:
	if swimming:
		_character.take_pose(&"swim" if moving else &"float")
	elif is_riding() or seated:
		_character.take_pose(&"sit")
	elif moving:
		_character.stride(_gait.clip(), maxf(_gait.clip_pace(), 0.4))
	elif _bending_left > 0.0:
		_character.take_pose(&"bend", 1.0, BEND_START)
	else:
		_character.take_pose(&"stand")


func _play_sfx(sound: StringName) -> void:
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", sound)


static func input_vector() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")


## Pousser le stick vers le haut fait marcher vers le fond de l'écran, quel que soit le plan.
static func screen_to_ground(input: Vector2, view_basis: Basis) -> Vector3:
	var right: Vector3 = Vector3(view_basis.x.x, 0.0, view_basis.x.z).normalized()
	var back: Vector3 = Vector3(view_basis.z.x, 0.0, view_basis.z.z).normalized()
	return (right * input.x + back * input.y).limit_length(1.0)
