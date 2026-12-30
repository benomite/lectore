class_name Bird
extends Node3D

enum State { FLYING, LANDED, HOVERING }

const SPARROW: PackedScene = preload("res://assets/models/meshy/nature/moineau.glb")
const HEIGHT: float = 0.3
const LEANING_FORWARD: float = 0.4
const GLIDE_FROM: float = 0.5
const GLIDE_UNTIL: float = 0.8

signal landed
signal took_off

@export var fly_speed: float = 4.0
@export var arc_height: float = 1.6

var state: State = State.LANDED
var perch: int = -1
var rested: float = 0.0

var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _flown: float = 0.0
var _lands: bool = true
var _model: PaintedModel
var _wings: BirdWings


func _ready() -> void:
	_model = PaintedModel.of(SPARROW, HEIGHT)
	_model.name = "Sparrow"
	add_child(_model)
	_wings = BirdWings.on(_model, BirdWings.SPARROW)


func land_on(spot: Vector3, perch_index: int) -> void:
	global_position = spot
	perch = perch_index
	state = State.LANDED
	visible = true
	rested = 0.0


func fly_to(spot: Vector3, lands: bool, perch_index: int = -1) -> void:
	var was_landed: bool = state == State.LANDED
	_from = global_position
	_to = spot
	_flown = 0.0
	_lands = lands
	perch = perch_index
	state = State.FLYING
	visible = true
	if was_landed:
		took_off.emit()


func step(delta: float) -> void:
	match state:
		State.LANDED:
			rested += delta
			_move_wings(delta, BirdWings.Flight.FOLDED)
		State.HOVERING:
			_move_wings(delta, BirdWings.Flight.BEATING)
		State.FLYING:
			_fly(delta)


func _fly(delta: float) -> void:
	var distance: float = _from.distance_to(_to)
	_flown += fly_speed * delta
	var progress: float = 1.0 if distance <= 0.001 else clampf(_flown / distance, 0.0, 1.0)
	var arc: float = sin(progress * PI) * arc_height
	global_position = _from.lerp(_to, progress) + Vector3.UP * arc
	var heading: Vector3 = _to - _from
	if Vector2(heading.x, heading.z).length_squared() > 0.0001:
		rotation.y = atan2(heading.x, heading.z)
	_move_wings(delta, BirdWings.Flight.GLIDING if progress > GLIDE_FROM and progress < GLIDE_UNTIL else BirdWings.Flight.BEATING)
	if progress >= 1.0:
		global_position = _to
		if _lands:
			state = State.LANDED
			rested = 0.0
			landed.emit()
		else:
			state = State.HOVERING
			visible = false


func _move_wings(seconds: float, flight: BirdWings.Flight) -> void:
	_wings.move(seconds, flight)
	_model.rotation.x = _wings.openness * LEANING_FORWARD
