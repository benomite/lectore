class_name Enclosure
extends Node3D

const WALL_STOPS_AT: float = 0.35
const STEP: float = 0.1

var gates: Array[FieldGate] = []

var _walls: Array[PackedVector2Array]
var _height_at: Callable
var _distance_to_river: Callable
var _water: float


static func around(walls: Array[PackedVector2Array], height_at: Callable, distance_to_river: Callable, water: float) -> Enclosure:
	var enclosure: Enclosure = Enclosure.new()
	enclosure.name = "Enclosure"
	enclosure._walls = walls
	enclosure._height_at = height_at
	enclosure._distance_to_river = distance_to_river
	enclosure._water = water
	return enclosure


static func outline(walls: Array[PackedVector2Array]) -> PackedVector2Array:
	var around_it: PackedVector2Array = PackedVector2Array()
	for wall: PackedVector2Array in walls:
		around_it.append_array(wall)
	return around_it


func _ready() -> void:
	for i: int in _walls.size():
		add_child(DryStoneWall.along(_walls[i], _height_at, _is_on_dry_land))
		_hang_a_gate(_walls[i][-1], _walls[(i + 1) % _walls.size()][0])
		for reach: PackedVector2Array in _over_the_river(_walls[i]):
			add_child(WaterFence.across(reach[0], reach[1], _water))


func _hang_a_gate(from: Vector2, to: Vector2) -> void:
	var gate: FieldGate = FieldGate.between(Vector3(from.x, _height_at.call(from), from.y), Vector3(to.x, _height_at.call(to), to.y))
	add_child(gate)
	gates.append(gate)


func _is_on_dry_land(spot: Vector2) -> bool:
	return _distance_to_river.call(spot) > WALL_STOPS_AT


func _over_the_river(wall: PackedVector2Array) -> Array[PackedVector2Array]:
	var reaches: Array[PackedVector2Array] = []
	var entered: Vector2 = Vector2.INF
	for i: int in wall.size() - 1:
		for step: int in ceili(wall[i].distance_to(wall[i + 1]) / STEP):
			var spot: Vector2 = wall[i].move_toward(wall[i + 1], step * STEP)
			var is_wet: bool = _distance_to_river.call(spot) < WALL_STOPS_AT + DryStoneWall.STRIDE * 0.5
			if is_wet and entered == Vector2.INF:
				entered = spot
			elif not is_wet and entered != Vector2.INF:
				reaches.append(PackedVector2Array([entered, spot]))
				entered = Vector2.INF
	return reaches
