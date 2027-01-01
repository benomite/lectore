class_name PartShapes
extends RefCounted

const ROPE: StringName = &"rope"
const HEMP: Color = Color(0.86, 0.72, 0.5)
const PIN_RADIUS: float = 0.26
const PIN_OUT: float = 0.24
const SPOKES: int = 6

static var _carved: Dictionary = {}


static func turning(kind: StringName) -> Mesh:
	if not _carved.has(kind):
		var carved: MeshInstance3D = _carve(kind)
		_carved[kind] = carved.mesh
		carved.free()
	return _carved[kind]


static func trestle(kind: StringName) -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	var feet: Array = [-0.72, 0.72] if kind == MachinePart.SHAFT else ([0.0] if kind == MachinePart.STUB else [-0.085])
	var splay: float = 0.52 if kind == MachinePart.BIG_COG else 0.34
	for along: float in feet:
		for side: float in [-1.0, 1.0]:
			wood.beam(Vector3(along, -MachinePart.AXLE_HEIGHT, side * splay), Vector3(along, 0.1, -side * 0.05), 0.055)
		wood.beam(Vector3(along, -0.62, -splay * 0.68), Vector3(along, -0.62, splay * 0.68), 0.045)
	return wood.built("Trestle")


static func _carve(kind: StringName) -> MeshInstance3D:
	match kind:
		MachinePart.SHAFT, MachinePart.STUB:
			return _shaft(MachinePart.KINDS[kind]["half_length"])
		MachinePart.BIG_COG:
			return _big_cog()
		MachinePart.SMALL_COG:
			return _small_cog()
		MachinePart.PULLEY:
			return _pulley()
		MachinePart.CRANK:
			return _crank()
	return _coil()


static func _shaft(half: float) -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	wood.beam(Vector3(-half, 0.0, 0.0), Vector3(half, 0.0, 0.0), 0.11)
	for end: float in [-1.0, 1.0]:
		wood.pole(Vector3(end * (half - 0.14), 0.0, 0.0), Vector3(end * half, 0.0, 0.0), 0.095)
	return wood.built("Shaft")


static func _big_cog() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD)
	var count: int = MachinePart.KINDS[MachinePart.BIG_COG]["teeth"]
	for i: int in count:
		wood.board(Vector3(0.1, TAU * 0.6 / count * 1.12, 0.15), _out(i, count, 0.6), Vector3(TAU * i / count, 0.0, 0.0))
		wood.pole(_out(i, count, 0.64), _out(i, count, 0.81), 0.036, 0.026)
	for i: int in SPOKES:
		wood.beam(Vector3.ZERO, _out(i, SPOKES, 0.56), 0.08)
	wood.pole(Vector3(-0.125, 0.0, 0.0), Vector3(0.125, 0.0, 0.0), 0.14)
	return wood.built("BigCog")


static func _small_cog() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Color(0.95, 0.56, 0.42))
	wood.pole(Vector3(-0.05, 0.0, 0.0), Vector3(0.05, 0.0, 0.0), 0.19)
	wood.pole(Vector3(-0.125, 0.0, 0.0), Vector3(0.125, 0.0, 0.0), 0.09)
	var count: int = MachinePart.KINDS[MachinePart.SMALL_COG]["teeth"]
	for i: int in count:
		wood.pole(_out(i, count, 0.15), _out(i, count, 0.31), 0.036, 0.026)
	return wood.built("SmallCog")


static func _pulley() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Color(0.62, 0.78, 0.82))
	for side: float in [-1.0, 1.0]:
		wood.pole(Vector3(side * 0.045, 0.0, 0.0), Vector3(side * 0.085, 0.0, 0.0), 0.34)
	wood.pole(Vector3(-0.06, 0.0, 0.0), Vector3(0.06, 0.0, 0.0), 0.27)
	wood.pole(Vector3(-0.125, 0.0, 0.0), Vector3(0.125, 0.0, 0.0), 0.08)
	for side: float in [-1.0, 1.0]:
		wood.board(Vector3(0.02, 0.5, 0.07), Vector3(side * 0.092, 0.0, 0.0))
	return wood.built("Pulley")


static func _crank() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Color(0.95, 0.78, 0.42))
	wood.board(Vector3(0.07, 0.46, 0.15), Vector3(0.0, 0.12, 0.0))
	wood.pole(Vector3(-0.125, 0.0, 0.0), Vector3(0.125, 0.0, 0.0), 0.11)
	wood.pole(Vector3(0.0, PIN_RADIUS, 0.0), Vector3(PIN_OUT, PIN_RADIUS, 0.0), 0.04)
	return wood.built("Crank")


static func _coil() -> MeshInstance3D:
	var hemp: Joinery = Joinery.of(Joinery.PLASTER, HEMP)
	for turn: int in 4:
		var loop: TorusMesh = TorusMesh.new()
		loop.inner_radius = 0.13 + 0.012 * (turn % 2)
		loop.outer_radius = loop.inner_radius + 0.05
		loop.rings = 20
		loop.ring_segments = 8
		hemp.piece(loop, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.036 * (turn - 1.5), 0.0, 0.0)))
	return hemp.built("Coil")


static func _out(index: int, count: int, far: float) -> Vector3:
	return Vector3.UP.rotated(Vector3.RIGHT, TAU * index / count) * far
