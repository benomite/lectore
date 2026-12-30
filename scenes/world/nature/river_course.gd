class_name RiverCourse
extends RefCounted

const BENDS_BETWEEN_POINTS: int = 6
const BRIDGE_CALM: float = 60.0
const SLICE: float = 1.0

var line: PackedVector2Array

var _course: Curve2D = Curve2D.new()
var _half_width: float
var _half_width_under_bridges: float
var _bridges: Array[RiverCrossing]


func _init(written: Dictionary, bridges: Array[RiverCrossing]) -> void:
	_half_width = written["half_width"]
	_half_width_under_bridges = written["half_width_under_bridges"]
	_bridges = bridges
	line = VillagePlan.curved(VillagePlan.points(written["line"]), BENDS_BETWEEN_POINTS)
	for bend: Vector2 in line:
		_course.add_point(bend)
	_course.bake_interval = SLICE
	_course.get_baked_length()


func distance_to(spot: Vector2) -> float:
	var nearest: Vector2 = nearest_middle(spot)
	return spot.distance_to(nearest) - half_width_at(nearest)


func distance_to_middle(spot: Vector2) -> float:
	return spot.distance_to(nearest_middle(spot))


func nearest_middle(spot: Vector2) -> Vector2:
	return _course.get_closest_point(spot)


func half_width_at(middle: Vector2) -> float:
	var width: float = _half_width
	for bridge: RiverCrossing in _bridges:
		var away: float = middle.distance_squared_to(bridge.middle)
		width = minf(width, lerpf(_half_width_under_bridges, _half_width, away / (away + BRIDGE_CALM)))
	return width


func ribbon(margin: float) -> ArrayMesh:
	var brush: SurfaceTool = SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	brush.set_normal(Vector3.UP)
	var travelled: float = 0.0
	while travelled <= _course.get_baked_length():
		var here: Transform2D = _course.sample_baked_with_rotation(travelled)
		var reach: float = _half_width + margin
		for side: float in [-reach, reach]:
			var bank: Vector2 = here * Vector2(0.0, side)
			brush.set_uv(Vector2(side, travelled))
			brush.add_vertex(Vector3(bank.x, 0.0, bank.y))
		travelled += SLICE
	return brush.commit()


func bounds(margin: float) -> Rect2:
	var around: Rect2 = Rect2(line[0], Vector2.ZERO)
	for bend: Vector2 in line:
		around = around.expand(bend)
	return around.grow(_half_width + margin)
