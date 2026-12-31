class_name Critter
extends Node3D

const HOP_HEIGHT: float = 0.45
const HOP_SECONDS: float = 0.55
const STEP_BOB: float = 0.03
const STEPS_PER_METRE: float = 9.0
const TURN_RATE: float = 6.0
const SMALLEST_REST: float = 1.0
const LONGEST_REST: float = 4.0
const PAUSE_WHEN_PETTED: float = 3.0
const HOP_LEAN: float = 0.22
const TUCKED_SECONDS: float = 3.2
const TUCKED_SINK: float = 0.32
const TUCK_RATE: float = 7.0
const PEEK_RATE: float = 1.6
const PECKS_FROM: float = 0.42
const PECK_LEAN: float = 0.55
const PECK_RATE: float = 6.0

var roaming: float = 0.0
var pace: float = 0.4
var on_walkway: Callable = VillageRelief.on_walkway

var _model: PaintedModel
var _wings: BirdWings
var _plumage: Dictionary = {}
var _tucked: float = 0.0
var _home: Vector3
var _goal: Vector3
var _resting: float = 0.0
var _hop_left: float = 0.0
var _tucked_left: float = 0.0
var _walked: float = 0.0
var _pecks: bool = false
var _pecked_for: float = 0.0
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()


static func of(scene: PackedScene, tall: float, roams: float = 0.0, walks: float = 0.4) -> Critter:
	var critter: Critter = Critter.new()
	critter._model = PaintedModel.of(scene, tall)
	critter.roaming = roams
	critter.pace = walks
	return critter


static func winged(scene: PackedScene, tall: float, plumage: Dictionary, roams: float = 0.0, walks: float = 0.4) -> Critter:
	var critter: Critter = Critter.of(scene, tall, roams, walks)
	critter._plumage = plumage
	return critter


func _ready() -> void:
	add_child(_model)
	if not _plumage.is_empty():
		_wings = BirdWings.on(_model, _plumage)
	_home = position
	_goal = position
	_chance.seed = hash(name)


func _process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	_hop_left = maxf(0.0, _hop_left - seconds)
	_tucked_left = maxf(0.0, _tucked_left - seconds)
	var leap: float = sin(PI * _hop_left / HOP_SECONDS)
	_tucked = lerpf(_tucked, 1.0 if is_tucked_in() else 0.0, minf(1.0, (TUCK_RATE if is_tucked_in() else PEEK_RATE) * seconds))
	_model.position.y = leap * HOP_HEIGHT - _tucked * TUCKED_SINK * _model.height
	_model.rotation.x = _peck(seconds) - leap * HOP_LEAN
	if _wings != null:
		_wings.move(seconds, BirdWings.Flight.BEATING if is_hopping() else BirdWings.Flight.FOLDED)
	if _resting > 0.0:
		_resting -= seconds
	elif Vector2(position.x - _goal.x, position.z - _goal.z).length() < 0.05:
		_choose_where_to_go()
	else:
		_walk(seconds)


func hop() -> void:
	_hop_left = HOP_SECONDS
	_resting = PAUSE_WHEN_PETTED


func come_and_peck(spot: Vector3) -> void:
	var way: Vector3 = Vector3(position.x - spot.x, 0.0, position.z - spot.z)
	if is_hopping():
		return
	_goal = spot + way.normalized() * PECKS_FROM * 0.9
	if way.length() < PECKS_FROM:
		look_at_spot(spot)
		_goal = position
		_pecks = true
	_resting = 0.0


func tuck_in() -> void:
	_tucked_left = TUCKED_SECONDS
	_resting = TUCKED_SECONDS


func is_tucked_in() -> bool:
	return _tucked_left > 0.0


func is_hopping() -> bool:
	return _hop_left > 0.0


func look_at_spot(spot: Vector3) -> void:
	rotation.y = atan2(spot.x - global_position.x, spot.z - global_position.z)


func _peck(seconds: float) -> float:
	_pecked_for = _pecked_for + seconds if _pecks else 0.0
	_pecks = false
	return maxf(0.0, sin(_pecked_for * PECK_RATE) * sin(_pecked_for * 1.3)) * PECK_LEAN


func _choose_where_to_go() -> void:
	_resting = _chance.randf_range(SMALLEST_REST, LONGEST_REST)
	if roaming > 0.0:
		_goal = _home + Vector3(roaming, 0.0, 0.0).rotated(Vector3.UP, _chance.randf() * TAU) * sqrt(_chance.randf())


func _walk(seconds: float) -> void:
	var way: Vector3 = _goal - position
	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), minf(1.0, TURN_RATE * seconds))
	position = on_walkway.call(position.move_toward(_goal, pace * seconds))
	_walked += pace * seconds
	_model.position.y += absf(sin(_walked * STEPS_PER_METRE)) * STEP_BOB
