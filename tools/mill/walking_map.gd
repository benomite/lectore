extends RefCounted

const CELL: float = 0.3
const BODY: float = 0.36
const WIDEST_LOOK: int = 8

var _grid: AStarGrid2D = AStarGrid2D.new()


func _init(area: Rect2, mill: MillScene) -> void:
	_grid.region = Rect2i((area.position / CELL).floor(), (area.size / CELL).ceil())
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = BODY
	body.height = 1.2
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = Solids.WALLS | Solids.FURNITURE
	query.exclude = [mill.postman().get_rid()]
	var space: PhysicsDirectSpaceState3D = mill.postman().get_world_3d().direct_space_state
	for x: int in range(_grid.region.position.x, _grid.region.end.x):
		for y: int in range(_grid.region.position.y, _grid.region.end.y):
			var spot: Vector2 = Vector2(x, y) * CELL
			query.transform.origin = Vector3(spot.x, mill.postman().walk_height.call(spot) + 0.8, spot.y)
			_grid.set_point_solid(Vector2i(x, y), not space.intersect_shape(query, 1).is_empty())


func way(from: Vector3, to: Vector3) -> PackedVector2Array:
	var start: Vector2i = _nearest_free(from)
	var end: Vector2i = _nearest_free(to)
	return _grid.get_point_path(start, end, true)


func _nearest_free(at: Vector3) -> Vector2i:
	var cell: Vector2i = Vector2i((Vector2(at.x, at.z) / CELL).round()).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	var nearest: Vector2i = cell
	var shortest: float = INF
	for x: int in range(-WIDEST_LOOK, WIDEST_LOOK + 1):
		for y: int in range(-WIDEST_LOOK, WIDEST_LOOK + 1):
			var around: Vector2i = cell + Vector2i(x, y)
			var away: float = Vector2(x, y).length()
			if away < shortest and _grid.region.has_point(around) and not _grid.is_point_solid(around):
				shortest = away
				nearest = around
	return nearest
