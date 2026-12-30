class_name ReliefMesh
extends RefCounted

const FARTHEST: float = 130.0
const COARSE_STEP: float = 6.0
const VILLAGE_STEP: float = 1.0
const WATERSIDE_STEP: float = 0.5
const SKIPPED_NEAR: float = 0.01

var mesh: ArrayMesh

var _xs: PackedFloat32Array
var _zs: PackedFloat32Array
var _heights: PackedFloat32Array = PackedFloat32Array()


func _init(sculpt: Callable, village: Rect2, fine_across: Array[Vector2], fine_along: Array[Vector2]) -> void:
	_xs = _lines(village.position.x, village.end.x, fine_across)
	_zs = _lines(village.position.y, village.end.y, fine_along)
	for z: float in _zs:
		for x: float in _xs:
			_heights.append(sculpt.call(Vector2(x, z)))
	mesh = _build()


func height_at(spot: Vector2) -> float:
	var column: int = clampi(_xs.bsearch(spot.x, false) - 1, 0, _xs.size() - 2)
	var row: int = clampi(_zs.bsearch(spot.y, false) - 1, 0, _zs.size() - 2)
	var across: float = (spot.x - _xs[column]) / (_xs[column + 1] - _xs[column])
	var along: float = (spot.y - _zs[row]) / (_zs[row + 1] - _zs[row])
	var far_corner: float = _height(column + 1, row + 1)
	if across > along:
		var side: float = _height(column + 1, row)
		return _height(column, row) + (side - _height(column, row)) * across + (far_corner - side) * along
	var front: float = _height(column, row + 1)
	return _height(column, row) + (front - _height(column, row)) * along + (far_corner - front) * across


static func _lines(from: float, to: float, fine: Array[Vector2]) -> PackedFloat32Array:
	var lines: PackedFloat32Array = PackedFloat32Array()
	var at: float = -FARTHEST
	while at < FARTHEST:
		lines.append(at)
		var step: float = COARSE_STEP
		var next_start: float = from
		if at >= to - SKIPPED_NEAR:
			next_start = FARTHEST
		elif at >= from - SKIPPED_NEAR:
			step = WATERSIDE_STEP if fine.any(func(reach: Vector2) -> bool: return at >= reach.x and at < reach.y) else VILLAGE_STEP
			next_start = to
		at = minf(at + step, next_start)
	lines.append(FARTHEST)
	return lines


func _height(column: int, row: int) -> float:
	return _heights[row * _xs.size() + column]


func _build() -> ArrayMesh:
	var spots: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var corners: PackedInt32Array = PackedInt32Array()
	for row: int in _zs.size():
		for column: int in _xs.size():
			spots.append(Vector3(_xs[column], _height(column, row), _zs[row]))
			normals.append(_normal(column, row))
	for row: int in _zs.size() - 1:
		for column: int in _xs.size() - 1:
			var corner: int = row * _xs.size() + column
			var below: int = corner + _xs.size()
			corners.append_array([corner, corner + 1, below + 1, corner, below + 1, below])
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = spots
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_INDEX] = corners
	var built: ArrayMesh = ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return built


func _normal(column: int, row: int) -> Vector3:
	var west: int = maxi(column - 1, 0)
	var east: int = mini(column + 1, _xs.size() - 1)
	var north: int = maxi(row - 1, 0)
	var south: int = mini(row + 1, _zs.size() - 1)
	var slope_x: float = (_height(east, row) - _height(west, row)) / (_xs[east] - _xs[west])
	var slope_z: float = (_height(column, south) - _height(column, north)) / (_zs[south] - _zs[north])
	return Vector3(-slope_x, 1.0, -slope_z).normalized()
