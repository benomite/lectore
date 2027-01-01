class_name RopeLine
extends Node3D

const THICK: float = 0.022
const GROOVE: float = 0.28
const BELT_SAG: float = 0.05
const PIECES: int = 8
const LETS_A_PART_COME_FIRST: float = 0.35
const RIBBON: Color = Color(0.86, 0.2, 0.16)

var rope: MachineRope

var _strands: Array[MeshInstance3D] = []
var _ribbon: MeshInstance3D
var _run: float = 0.0

static var _hemp: Mesh


static func of(machine_rope: MachineRope) -> RopeLine:
	var line: RopeLine = RopeLine.new()
	line.name = "Rope"
	line.rope = machine_rope
	return line


func _ready() -> void:
	if rope == null or rope.pulled != null:
		return
	var knot: SphereMesh = SphereMesh.new()
	knot.radius = 0.055
	knot.height = 0.11
	knot.material = FlatPaint.of(RIBBON)
	_ribbon = MeshInstance3D.new()
	_ribbon.mesh = knot
	add_child(_ribbon)


func follow(speed: float, seconds: float) -> void:
	if rope.pulled != null:
		stretch([[pin_of(rope.from), ring_of(rope.pulled)]])
		return
	var sides: Array = []
	for height: float in [GROOVE, -GROOVE]:
		sides.append([_axle_of(rope.from) + Vector3.UP * height, _axle_of(rope.to) + Vector3.UP * height])
	stretch(sides)
	_run = fposmod(_run + speed * GROOVE * seconds * _way_round(), 2.0 * rope.length())
	var is_above: bool = _run < rope.length()
	var side: Array = sides[0 if is_above else 1]
	var share: float = _run / rope.length() if is_above else 2.0 - _run / rope.length()
	_ribbon.position = _hanging(side[0], side[1], share)


func stretch(sides: Array) -> void:
	while _strands.size() < sides.size() * PIECES:
		var strand: MeshInstance3D = MeshInstance3D.new()
		strand.mesh = _strand()
		add_child(strand)
		_strands.append(strand)
	for side: int in sides.size():
		for i: int in PIECES:
			_lay(_strands[side * PIECES + i], _hanging(sides[side][0], sides[side][1], float(i) / PIECES), _hanging(sides[side][0], sides[side][1], float(i + 1) / PIECES))


func gap_to(spot: Vector2) -> float:
	var from: Vector2 = MachineRope.place_of(rope.from)
	var to: Vector2 = MachineRope.place_of(rope.other_end())
	return Geometry2D.get_closest_point_to_segment(spot, from.lerp(to, 0.15), from.lerp(to, 0.85)).distance_to(spot) + LETS_A_PART_COME_FIRST


static func pin_of(crank: MachinePart) -> Vector3:
	return crank.standing() * Transform3D(Basis(Vector3.RIGHT, crank.angle), Vector3.ZERO) * Vector3(PartShapes.PIN_OUT * 0.8, PartShapes.PIN_RADIUS, 0.0)


static func ring_of(point: PullPoint) -> Vector3:
	return Vector3(point.spot.x, point.height, point.spot.y) + _toward_the_puller(point)


static func end_of(end: Variant) -> Vector3:
	if end is PullPoint:
		return ring_of(end)
	return pin_of(end) if (end as MachinePart).kind == MachinePart.CRANK else _axle_of(end)


static func _toward_the_puller(point: PullPoint) -> Vector3:
	return Vector3.DOWN * point.pulled * 0.3


static func _axle_of(part: MachinePart) -> Vector3:
	return part.standing().origin


func _way_round() -> float:
	return signf(rope.from.across().dot(rope.from.spot.direction_to(rope.to.spot)))


static func _hanging(from: Vector3, to: Vector3, share: float) -> Vector3:
	return from.lerp(to, share) + Vector3.DOWN * BELT_SAG * from.distance_to(to) * 0.25 * 4.0 * share * (1.0 - share)


static func _lay(strand: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	if along.length() < 0.001:
		return
	var up: Vector3 = along.normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	strand.transform = Transform3D(Basis(side, along, side.cross(up)), (from + to) * 0.5)


static func _strand() -> Mesh:
	if _hemp == null:
		var made: MeshInstance3D = Joinery.of(Joinery.PLASTER, PartShapes.HEMP).pole(Vector3.DOWN * 0.5, Vector3.UP * 0.5, THICK).built("Strand")
		_hemp = made.mesh
		made.free()
	return _hemp
