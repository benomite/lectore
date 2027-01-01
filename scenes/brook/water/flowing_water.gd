class_name FlowingWater
extends RefCounted

const GRAVITY: float = 9.8
const STEP: float = 0.05
const DRAG: float = 0.982
const FILM: float = 0.004
const FASTEST: float = 2.5

var columns: int
var rows: int
var cell: float
var bed: PackedFloat32Array = PackedFloat32Array()
var depth: PackedFloat32Array = PackedFloat32Array()
var springs: Dictionary = {}

var _eastward: PackedFloat32Array = PackedFloat32Array()
var _southward: PackedFloat32Array = PackedFloat32Array()
var _pipe: float


func _init(wide: int, long: int, cell_size: float, height_of: Callable) -> void:
	columns = wide
	rows = long
	cell = cell_size
	_pipe = STEP * GRAVITY * cell
	for grid: PackedFloat32Array in [bed, depth, _eastward, _southward]:
		grid.resize(columns * rows)
	for row: int in rows:
		for column: int in columns:
			bed[row * columns + column] = height_of.call(column, row)


func pour(index: int, cubic_metres_a_second: float) -> void:
	springs[index] = cubic_metres_a_second


func fill_to(level: float, cells: Array[int]) -> void:
	for index: int in cells:
		depth[index] = maxf(0.0, level - bed[index])


func advance(seconds: float) -> void:
	for step: int in roundi(seconds / STEP):
		flow_once()


func flow_once() -> void:
	for index: int in springs:
		depth[index] += springs[index] * STEP / (cell * cell)
	_push_toward_the_low_side()
	_never_give_more_than_there_is()
	_carry_the_water()
	_let_the_edges_drain()


func level_at(index: int) -> float:
	return bed[index] + depth[index]


func current_at(index: int) -> Vector2:
	if depth[index] < FILM * 4.0 or index % columns == 0 or index < columns:
		return Vector2.ZERO
	var through: Vector2 = Vector2(_eastward[index] + _eastward[index - 1], _southward[index] + _southward[index - columns]) * 0.5
	return (through / (cell * maxf(depth[index], 0.05))).limit_length(FASTEST)


func volume() -> float:
	var all: float = 0.0
	for deep: float in depth:
		all += deep
	return all * cell * cell


func _push_toward_the_low_side() -> void:
	for row: int in rows - 1:
		var index: int = row * columns
		for column: int in columns - 1:
			var here: float = depth[index]
			var level: float = bed[index] + here
			var east: int = index + 1
			if here > FILM or depth[east] > FILM:
				_eastward[index] = _eastward[index] * DRAG + _pipe * (level - bed[east] - depth[east]) * maxf(0.03, minf(0.5, maxf(level, bed[east] + depth[east]) - maxf(bed[index], bed[east])))
			else:
				_eastward[index] = 0.0
			var south: int = index + columns
			if here > FILM or depth[south] > FILM:
				_southward[index] = _southward[index] * DRAG + _pipe * (level - bed[south] - depth[south]) * maxf(0.03, minf(0.5, maxf(level, bed[south] + depth[south]) - maxf(bed[index], bed[south])))
			else:
				_southward[index] = 0.0
			index += 1


func _never_give_more_than_there_is() -> void:
	var share: float = cell * cell / STEP
	for row: int in range(1, rows - 1):
		var index: int = row * columns + 1
		for column: int in range(1, columns - 1):
			var east: float = _eastward[index]
			var west: float = _eastward[index - 1]
			var south: float = _southward[index]
			var north: float = _southward[index - columns]
			var leaving: float = maxf(east, 0.0) + maxf(-west, 0.0) + maxf(south, 0.0) + maxf(-north, 0.0)
			if leaving > 0.0 and leaving > depth[index] * share:
				var kept: float = depth[index] * share / leaving
				if east > 0.0:
					_eastward[index] = east * kept
				if west < 0.0:
					_eastward[index - 1] = west * kept
				if south > 0.0:
					_southward[index] = south * kept
				if north < 0.0:
					_southward[index - columns] = north * kept
			index += 1


func _carry_the_water() -> void:
	var share: float = STEP / (cell * cell)
	for row: int in range(1, rows - 1):
		var index: int = row * columns + 1
		for column: int in range(1, columns - 1):
			var gained: float = _eastward[index - 1] - _eastward[index] + _southward[index - columns] - _southward[index]
			if gained != 0.0:
				depth[index] = maxf(0.0, depth[index] + gained * share)
			index += 1


func _let_the_edges_drain() -> void:
	for column: int in columns:
		depth[column] = 0.0
		depth[(rows - 1) * columns + column] = 0.0
	for row: int in rows:
		depth[row * columns] = 0.0
		depth[row * columns + columns - 1] = 0.0
