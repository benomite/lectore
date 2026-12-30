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
const WING_BEATS_PER_HOP: float = 4.0
const WING_SPREAD: float = 0.28
const TUCKED_SECONDS: float = 3.2
const TUCKED_SIZE: Vector3 = Vector3(0.8, 0.72, 0.6)
const TUCK_RATE: float = 7.0
const PEEK_RATE: float = 1.6

var roaming: float = 0.0
var pace: float = 0.4

var _model: PaintedModel
var _home: Vector3
var _goal: Vector3
var _resting: float = 0.0
var _hop_left: float = 0.0
var _tucked_left: float = 0.0
var _walked: float = 0.0
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()


static func of(scene: PackedScene, tall: float, roams: float = 0.0, walks: float = 0.4) -> Critter:
	var critter: Critter = Critter.new()
	critter._model = PaintedModel.of(scene, tall)
	critter.roaming = roams
	critter.pace = walks
	return critter


func _ready() -> void:
	add_child(_model)
	_home = position
	_goal = position
	_chance.seed = hash(name)


func _process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	_hop_left = maxf(0.0, _hop_left - seconds)
	_tucked_left = maxf(0.0, _tucked_left - seconds)
	_model.position.y = sin(PI * _hop_left / HOP_SECONDS) * HOP_HEIGHT
	_shape_the_body(seconds)
	if _resting > 0.0:
		_resting -= seconds
	elif Vector2(position.x - _goal.x, position.z - _goal.z).length() < 0.05:
		_choose_where_to_go()
	else:
		_walk(seconds)


func hop() -> void:
	_hop_left = HOP_SECONDS
	_resting = PAUSE_WHEN_PETTED


func tuck_in() -> void:
	_tucked_left = TUCKED_SECONDS
	_resting = TUCKED_SECONDS


func is_tucked_in() -> bool:
	return _tucked_left > 0.0


func is_hopping() -> bool:
	return _hop_left > 0.0


func look_at_spot(spot: Vector3) -> void:
	rotation.y = atan2(spot.x - global_position.x, spot.z - global_position.z)


func _shape_the_body(seconds: float) -> void:
	var wings: float = absf(sin(PI * WING_BEATS_PER_HOP * _hop_left / HOP_SECONDS)) * WING_SPREAD
	if is_hopping():
		_model.scale = Vector3(1.0 + wings, 1.0 - wings * 0.3, 1.0)
	else:
		var wanted: Vector3 = TUCKED_SIZE if is_tucked_in() else Vector3.ONE
		_model.scale = _model.scale.lerp(wanted, minf(1.0, (TUCK_RATE if is_tucked_in() else PEEK_RATE) * seconds))


func _choose_where_to_go() -> void:
	_resting = _chance.randf_range(SMALLEST_REST, LONGEST_REST)
	if roaming > 0.0:
		_goal = _home + Vector3(roaming, 0.0, 0.0).rotated(Vector3.UP, _chance.randf() * TAU) * sqrt(_chance.randf())


func _walk(seconds: float) -> void:
	var way: Vector3 = _goal - position
	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), minf(1.0, TURN_RATE * seconds))
	position = VillageRelief.on_walkway(position.move_toward(_goal, pace * seconds))
	_walked += pace * seconds
	_model.position.y += absf(sin(_walked * STEPS_PER_METRE)) * STEP_BOB
