class_name Bird
extends Node3D

enum State { FLYING, LANDED, HOVERING }

const SPARROW: Texture2D = preload("res://assets/art/nature/moineau_v1.png")
const HEIGHT: float = 0.38
const FLUTTER: float = 0.22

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
var _clock: float = 0.0
var _painting: MeshInstance3D


func _ready() -> void:
	_painting = MeshInstance3D.new()
	_painting.name = "Painting"
	_painting.mesh = PaintedGroup.card(SPARROW, HEIGHT)
	add_child(_painting)
	_set_wings(0.0)


func land_on(spot: Vector3, perch_index: int) -> void:
	global_position = spot
	perch = perch_index
	state = State.LANDED
	visible = true
	rested = 0.0
	_set_wings(0.0)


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
		State.HOVERING:
			_clock += delta
			_set_wings(_clock * 14.0)
		State.FLYING:
			_fly(delta)


func _fly(delta: float) -> void:
	_clock += delta
	var distance: float = _from.distance_to(_to)
	_flown += fly_speed * delta
	var progress: float = 1.0 if distance <= 0.001 else clampf(_flown / distance, 0.0, 1.0)
	var arc: float = sin(progress * PI) * arc_height
	global_position = _from.lerp(_to, progress) + Vector3.UP * arc
	var heading: Vector3 = _to - _from
	if absf(heading.x) > 0.01:
		scale.x = -1.0 if heading.x < 0.0 else 1.0
	_set_wings(_clock * 18.0)
	if progress >= 1.0:
		global_position = _to
		if _lands:
			state = State.LANDED
			rested = 0.0
			_set_wings(0.0)
			landed.emit()
		else:
			state = State.HOVERING
			visible = false


func _set_wings(phase: float) -> void:
	_painting.scale.y = 1.0 + sin(phase) * FLUTTER
