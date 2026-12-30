class_name WalkingWays
extends RefCounted

const BODY_RADIUS: float = 0.45
const SHOULDER: float = 0.35
const BODY_HEIGHT: float = 1.5
const LOOK_STEP: float = 0.4
const NEAREST_FREE_REACH: int = 4

var _village: Rect2i = Rect2i(VillagePlan.edges)
var _grid: AStarGrid2D = AStarGrid2D.new()
var _asked_from: Vector2i = Vector2i.MAX
var _asked_to: Vector2i = Vector2i.MAX
var _way: Array[Vector2i] = []


func _init(world: World3D, walker: CollisionObject3D, is_water: Callable = Callable()) -> void:
	_grid.region = _village
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var body := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	body.shape = capsule
	body.collision_mask = Solids.WALLS | Solids.FURNITURE
	body.exclude = [walker.get_rid()]
	for x: int in range(_village.position.x, _village.end.x):
		for z: int in range(_village.position.y, _village.end.y):
			body.transform.origin = Vector3(x, VillageRelief.walk_height_at(Vector2(x, z)) + BODY_HEIGHT * 0.5 + 0.1, z)
			var wet: bool = is_water.is_valid() and is_water.call(Vector2(x, z))
			_grid.set_point_solid(Vector2i(x, z), wet or not world.direct_space_state.intersect_shape(body, 1).is_empty())


func heading(from: Vector3, to: Vector3) -> Vector3:
	var straight: Vector3 = _on_the_ground(to - from).normalized()
	if _sees(from, to):
		return straight
	var farthest_seen: Vector3 = to
	for cell: Vector2i in _way_between(_cell_near(from), _cell_near(to)):
		var corner := Vector3(cell.x, 0.0, cell.y)
		if _on_the_ground(corner - from).length() < BODY_RADIUS:
			continue
		if farthest_seen != to and not _sees(from, corner):
			break
		farthest_seen = corner
	return _on_the_ground(farthest_seen - from).normalized()


func _way_between(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if from != _asked_from or to != _asked_to:
		_asked_from = from
		_asked_to = to
		_way = _grid.get_id_path(from, to)
	return _way


func _sees(from: Vector3, to: Vector3) -> bool:
	var line: Vector3 = _on_the_ground(to - from)
	var shoulder: Vector3 = line.normalized().cross(Vector3.UP) * SHOULDER
	var steps: int = ceili(line.length() / LOOK_STEP)
	for i: int in steps:
		for side: Vector3 in [-shoulder, Vector3.ZERO, shoulder]:
			var cell: Vector2i = _cell(from + line * i / steps + side)
			if cell != _cell(from) and cell != _cell(to) and _is_wall(cell):
				return false
	return true


func _cell_near(point: Vector3) -> Vector2i:
	var cell: Vector2i = _cell(point)
	var nearest: Vector2i = cell
	var shortest: float = INF
	for x: int in range(-NEAREST_FREE_REACH, NEAREST_FREE_REACH + 1):
		for z: int in range(-NEAREST_FREE_REACH, NEAREST_FREE_REACH + 1):
			var free: Vector2i = cell + Vector2i(x, z)
			var away: float = Vector2(free.x - point.x, free.y - point.z).length()
			if away < shortest and not _is_wall(free):
				shortest = away
				nearest = free
	return nearest


func _is_wall(cell: Vector2i) -> bool:
	return not _village.has_point(cell) or _grid.is_point_solid(cell)


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x), roundi(point.z))


func _on_the_ground(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
