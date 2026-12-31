class_name PieceView
extends Node3D
## Montre une piece posee : le bois, l'eau dedans, ce qui tourne et ce qui monte.

const ROPE_GAP: float = 0.3
const TURNS_PER_METRE: float = 1.6

var piece: Piece

var _turning: Node3D
var _water: MeshInstance3D
var _buckets: Array[Node3D] = []
var _loop: float = 0.0


static func of(shown: Piece) -> PieceView:
	var view: PieceView = PieceView.new()
	view.piece = shown
	return view


func _ready() -> void:
	match piece.kind:
		Piece.Kind.PROP:
			prop(self, piece.a, piece.b)
		Piece.Kind.GUTTER:
			gutter(self, piece.a, piece.b)
			_water = Craft.box(self, Vector3(0.24, 0.07, 1.0), Vector3.ZERO, Craft.WATER)
		Piece.Kind.WHEEL:
			_turning = wheel(self, piece.a, _axle())
		Piece.Kind.PULLEY:
			_turning = pulley(self, piece.a, Vector3.BACK)
		Piece.Kind.ROPE:
			rope(self, piece.a, piece.b)
			for end: Piece in [piece.from, piece.to]:
				end.set_meta("rope_way", (piece.b - piece.a) * Vector3(1.0, 0.0, 1.0))


func _process(delta: float) -> void:
	match piece.kind:
		Piece.Kind.GUTTER:
			_show_water()
		Piece.Kind.WHEEL, Piece.Kind.PULLEY:
			if piece.kind == Piece.Kind.PULLEY and piece.has_meta("rope_way"):
				var way: Vector3 = piece.get_meta("rope_way")
				if way.length() > 0.1:
					_turning.get_parent_node_3d().basis = Basis.looking_at(way.cross(Vector3.UP).normalized(), Vector3.UP)
			_turning.rotate_object_local(Vector3.BACK, piece.speed * TURNS_PER_METRE * delta)
		Piece.Kind.ROPE:
			_show_buckets(delta)


func glow(on: bool, can: bool = true) -> void:
	for part: Node in find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_overlay = null if not on else Craft.paint(Color(1.0, 0.95, 0.7, 0.45) if can else Color(0.75, 0.4, 0.3, 0.35))


func _axle() -> Vector3:
	return Hill.river_way(piece.a).cross(Vector3.UP) if Hill.is_river(piece.a) else Vector3.BACK


func _show_water() -> void:
	_water.visible = piece.filled > 0.02
	if not _water.visible:
		return
	var out: Vector3 = piece.outlet if piece.outlet != Vector3.ZERO else piece.foot()
	var source: Vector3 = piece.a if out.distance_to(piece.b) < 0.01 else piece.b
	var front: Vector3 = source.lerp(out, piece.filled)
	var deep: float = 0.05 + 0.05 * clampf(piece.flow, 0.0, 1.5)
	if source.distance_to(front) > 0.02:
		_water.transform = _along(source, front, source.distance_to(front)).translated(Vector3.UP * (0.02 + deep * 0.5))


func _show_buckets(delta: float) -> void:
	while _buckets.size() < piece.buckets:
		_buckets.append(bucket(self))
	while _buckets.size() > piece.buckets:
		_buckets.pop_back().queue_free()
	if _buckets.is_empty():
		return
	var low: Vector3 = piece.lower_wheel().a
	var high: Vector3 = piece.upper_wheel().a
	var length: float = low.distance_to(high)
	var side: Vector3 = _side(low, high)
	_loop = fmod(_loop + piece.speed * delta * 1.4, length * 2.0)
	for i: int in _buckets.size():
		var along: float = fmod(_loop + i * length * 2.0 / _buckets.size(), length * 2.0)
		var climbing: bool = along < length
		var spot: Vector3 = low.lerp(high, along / length if climbing else 2.0 - along / length) + side * (1.0 if climbing else -1.0)
		_buckets[i].position = spot
		_buckets[i].rotation = Vector3(0.0 if climbing else PI, 0.0, 0.0)
		(_buckets[i].get_child(1) as Node3D).visible = climbing and piece.flow > 0.01


static func _side(low: Vector3, high: Vector3) -> Vector3:
	var way: Vector3 = low.direction_to(high)
	var across: Vector3 = way.cross(Vector3.UP)
	return Vector3.RIGHT * ROPE_GAP if across.length() < 0.05 else across.normalized().cross(way) * ROPE_GAP


static func _along(from: Vector3, to: Vector3, length: float) -> Transform3D:
	return Transform3D(Basis.looking_at(from.direction_to(to), Vector3.UP).scaled_local(Vector3(1.0, 1.0, length)), (from + to) * 0.5)


static func prop(holder: Node3D, foot: Vector3, head: Vector3) -> void:
	Craft.tube(holder, foot + Vector3.DOWN * 0.2, head + Vector3.DOWN * 0.12, 0.085, Craft.WOOD, 0.07)
	Craft.box(holder, Vector3(0.5, 0.08, 0.5), foot + Vector3.UP * 0.04, Craft.DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		Craft.tube(holder, head + Vector3(0.0, -0.2, 0.0), head + Vector3(side * 0.24, 0.06, 0.0), 0.045, Craft.DARK_WOOD)
		Craft.tube(holder, head + Vector3(0.0, -0.2, 0.0), head + Vector3(0.0, 0.0, side * 0.24), 0.045, Craft.DARK_WOOD)


static func gutter(holder: Node3D, a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) < 0.05:
		Craft.box(holder, Vector3(0.44, 0.1, 0.44), a, Craft.WOOD)
		return
	var frame: Node3D = Node3D.new()
	holder.add_child(frame)
	var length: float = a.distance_to(b)
	frame.transform = _along(a, b, 1.0)
	Craft.box(frame, Vector3(0.4, 0.05, length + 0.12), Vector3.ZERO, Craft.WOOD)
	for side: float in [-1.0, 1.0]:
		Craft.box(frame, Vector3(0.05, 0.2, length + 0.12), Vector3(side * 0.18, 0.08, 0.0), Craft.DARK_WOOD)
	for end: Vector3 in [a, b]:
		var ground: Vector3 = Hill.ground(end)
		if end.y - ground.y < Piece.GUTTER_LEGS + 0.1:
			for side: float in [-1.0, 1.0]:
				Craft.tube(holder, ground + Vector3(side * 0.22, -0.1, 0.0), end + Vector3(side * 0.1, 0.0, 0.0), 0.035, Craft.DARK_WOOD)


static func wheel(holder: Node3D, hub: Vector3, axle: Vector3) -> Node3D:
	var stand: Node3D = Node3D.new()
	holder.add_child(stand)
	stand.transform = Transform3D(Basis.looking_at(axle, Vector3.UP), hub)
	var turning: Node3D = Node3D.new()
	stand.add_child(turning)
	for i: int in 8:
		var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * i / 8.0)
		Craft.tube(turning, Vector3.ZERO, out * 1.05, 0.05, Craft.WOOD)
		var paddle: MeshInstance3D = Craft.box(turning, Vector3(0.06, 0.4, 0.7), out * 1.05, Craft.DARK_WOOD)
		paddle.rotation.z = TAU * i / 8.0
		var next: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 8.0)
		Craft.tube(turning, out * 0.85, next * 0.85, 0.04, Craft.WOOD)
	Craft.tube(turning, Vector3.FORWARD * 0.6, Vector3.BACK * 0.6, 0.08, Craft.INK)
	var down: float = hub.y - Hill.height(hub.x, hub.z) + 0.1
	for side: float in [-1.0, 1.0]:
		for lean: float in [-1.0, 1.0]:
			Craft.tube(stand, Vector3(0.0, 0.0, side * 0.55), Vector3(lean * 0.6, -down, side * 0.6), 0.05, Craft.DARK_WOOD)
	return turning


static func pulley(holder: Node3D, hub: Vector3, axle: Vector3) -> Node3D:
	var stand: Node3D = Node3D.new()
	holder.add_child(stand)
	stand.transform = Transform3D(Basis.looking_at(axle, Vector3.UP), hub)
	var turning: Node3D = Node3D.new()
	stand.add_child(turning)
	for i: int in 10:
		var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * i / 10.0) * 0.3
		var next: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 10.0) * 0.3
		Craft.tube(turning, out, next, 0.05, Craft.METAL)
		if i % 2 == 0:
			Craft.tube(turning, Vector3.ZERO, out, 0.03, Craft.INK)
	Craft.tube(turning, Vector3.FORWARD * 0.2, Vector3.BACK * 0.2, 0.05, Craft.INK)
	var above: float = hub.y - Hill.height(hub.x, hub.z)
	var down: float = above if above < 1.0 else Piece.HUB_ABOVE
	for side: float in [-1.0, 1.0]:
		Craft.tube(stand, Vector3(0.0, 0.0, side * 0.17), Vector3(0.0, -down, side * (0.17 if above >= 1.0 else 0.3)), 0.04, Craft.DARK_WOOD)
	return turning


static func rope(holder: Node3D, a: Vector3, b: Vector3) -> void:
	var side: Vector3 = _side(a, b)
	for way: float in [-1.0, 1.0]:
		Craft.tube(holder, a + side * way, b + side * way, 0.03, Craft.ROPE)


static func bucket(holder: Node3D) -> Node3D:
	var made: Node3D = Node3D.new()
	holder.add_child(made)
	Craft.tube(made, Vector3(0.0, -0.2, 0.0), Vector3(0.0, 0.16, 0.0), 0.15, Craft.WOOD, 0.2)
	Craft.tube(made, Vector3(0.0, 0.15, 0.0), Vector3(0.0, 0.18, 0.0), 0.17, Craft.WATER)
	return made


## La meme piece, petite ou en tas : sur le sol, dans les bras, ou en transparence avant de poser.
static func sample(kind: int) -> Node3D:
	var made: Node3D = Node3D.new()
	match kind:
		Piece.Kind.PROP:
			for i: int in 3:
				Craft.tube(made, Vector3(-0.7, 0.1 + 0.16 * (i % 2), i * 0.13 - 0.13), Vector3(0.7, 0.1 + 0.16 * (i % 2), i * 0.13 - 0.13), 0.07, Craft.WOOD)
				Craft.box(made, Vector3(0.08, 0.3, 0.12), Vector3(0.7, 0.1 + 0.16 * (i % 2), i * 0.13 - 0.13), Craft.DARK_WOOD)
		Piece.Kind.GUTTER:
			for i: int in 2:
				Craft.box(made, Vector3(1.7, 0.05, 0.34), Vector3(0.0, 0.06 + i * 0.2, 0.0), Craft.WOOD)
				for side: float in [-1.0, 1.0]:
					Craft.box(made, Vector3(1.7, 0.16, 0.05), Vector3(0.0, 0.12 + i * 0.2, side * 0.17), Craft.DARK_WOOD)
		Piece.Kind.BUCKETS:
			for spot: Vector3 in [Vector3(-0.24, 0.2, 0.0), Vector3(0.24, 0.2, 0.05), Vector3(0.0, 0.2, 0.32), Vector3(0.0, 0.55, 0.1)]:
				(bucket(made).get_child(1) as Node3D).visible = false
				(made.get_child(-1) as Node3D).position = spot
		Piece.Kind.WHEEL:
			for i: int in 8:
				var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * i / 8.0)
				Craft.tube(made, Vector3.UP * 0.75, Vector3.UP * 0.75 + out * 0.6, 0.04, Craft.WOOD)
				Craft.box(made, Vector3(0.05, 0.24, 0.4), Vector3.UP * 0.75 + out * 0.62, Craft.DARK_WOOD).rotation.z = TAU * i / 8.0
		Piece.Kind.PULLEY:
			for i: int in 10:
				Craft.tube(made, Vector3.UP * 0.4 + Vector3.UP.rotated(Vector3.BACK, TAU * i / 10.0) * 0.3, Vector3.UP * 0.4 + Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 10.0) * 0.3, 0.06, Craft.METAL)
			Craft.tube(made, Vector3(0.0, 0.4, -0.14), Vector3(0.0, 0.4, 0.14), 0.07, Craft.INK)
		Piece.Kind.ROPE:
			for j: int in 3:
				for i: int in 12:
					Craft.tube(made, Vector3(cos(TAU * i / 12.0) * 0.32, 0.06 + j * 0.08, sin(TAU * i / 12.0) * 0.32), Vector3(cos(TAU * (i + 1) / 12.0) * 0.32, 0.06 + j * 0.08, sin(TAU * (i + 1) / 12.0) * 0.32), 0.045, Craft.ROPE.lightened(0.25))
	return made
