class_name DryStoneWall
extends Node3D

const STRIDE: float = 1.1
const HEIGHT: float = 0.95
const THICKNESS: float = 0.46
const SUNK: float = 0.7
const UNEVEN: float = 0.09
const LEANS: float = 0.05
const STRIDES_BUILT_TOGETHER: int = 4
const CAPS_PER_STRIDE: int = 2
const CAP: Vector3 = Vector3(0.46, 0.34, 0.4)
const CAP_SHAPES: int = 4
const STOPS_ABOVE: float = 1.6
const FACE: Color = Color(0.94, 0.9, 0.84)

var _line: PackedVector2Array
var _height_at: Callable
var _is_built_at: Callable
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()


static func along(line: PackedVector2Array, height_at: Callable, is_built_at: Callable) -> DryStoneWall:
	var wall: DryStoneWall = DryStoneWall.new()
	wall.name = "DryStoneWall"
	wall._line = line
	wall._height_at = height_at
	wall._is_built_at = is_built_at
	wall._chance.seed = 1874
	return wall


func _ready() -> void:
	var stones: Joinery = Joinery.of(Joinery.STONE, FACE, 1.3)
	var solids: Array[CollisionShape3D] = []
	var caps: Array[Array] = []
	caps.resize(CAP_SHAPES)
	var strides: int = 0
	for stretch: PackedVector2Array in _stretches():
		if strides > 0 and strides % STRIDES_BUILT_TOGETHER == 0:
			add_child(stones.built("Courses"))
			stones = Joinery.of(Joinery.STONE, FACE, 1.3)
		strides += 1
		var from: Vector3 = _on_the_ground(stretch[0])
		var to: Vector3 = _on_the_ground(stretch[1])
		var turned: Basis = Basis.looking_at(to - from, Vector3.UP)
		var tall: float = HEIGHT + _chance.randf_range(-UNEVEN, UNEVEN)
		var length: float = from.distance_to(to) + 0.12
		var middle: Vector3 = (from + to) * 0.5
		var course: BoxMesh = BoxMesh.new()
		course.size = Vector3(THICKNESS, tall + SUNK, length)
		stones.piece(course, Transform3D(turned * Basis(Vector3.BACK, _chance.randf_range(-LEANS, LEANS)), middle + Vector3.UP * (tall - SUNK) * 0.5))
		solids.append(_solid(turned, middle, length))
		for i: int in CAPS_PER_STRIDE:
			var spot: Vector3 = from.lerp(to, (i + 0.5) / CAPS_PER_STRIDE) + Vector3.UP * (tall + CAP.y * 0.1)
			var rolled: Basis = turned * Basis.from_euler(Vector3(_chance.randf_range(-0.12, 0.12), _chance.randf_range(-0.5, 0.5), _chance.randf_range(-0.12, 0.12)))
			caps[_chance.randi() % CAP_SHAPES].append(Transform3D(rolled * Basis.from_scale(CAP * _chance.randf_range(0.9, 1.25)), spot))
	add_child(stones.built("Courses"))
	for shape: int in CAP_SHAPES:
		_lay_the_caps(shape, caps[shape])
	Solids.furniture(self, solids)


func _stretches() -> Array[PackedVector2Array]:
	var stretches: Array[PackedVector2Array] = []
	for i: int in _line.size() - 1:
		var count: int = maxi(1, roundi(_line[i].distance_to(_line[i + 1]) / STRIDE))
		for step: int in count:
			var from: Vector2 = _line[i].lerp(_line[i + 1], float(step) / count)
			var to: Vector2 = _line[i].lerp(_line[i + 1], float(step + 1) / count)
			if _is_built_at.call((from + to) * 0.5):
				stretches.append(PackedVector2Array([from, to]))
	return stretches


func _solid(turned: Basis, middle: Vector3, length: float) -> CollisionShape3D:
	var solid: CollisionShape3D = Solids.box(Vector3(THICKNESS, SUNK + STOPS_ABOVE, length))
	solid.transform = Transform3D(turned, middle + Vector3.UP * (STOPS_ABOVE - SUNK) * 0.5)
	return solid


func _lay_the_caps(shape: int, placed: Array) -> void:
	var stone: MeshInstance3D = SteppingStones.boulder(shape * 7 + 2)
	var row: MultiMeshInstance3D = MultiMeshInstance3D.new()
	row.name = "Caps%d" % shape
	row.multimesh = MultiMesh.new()
	row.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	row.multimesh.mesh = stone.mesh
	row.multimesh.instance_count = placed.size()
	for i: int in placed.size():
		row.multimesh.set_instance_transform(i, placed[i])
	stone.free()
	add_child(row)


func _on_the_ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, _height_at.call(spot), spot.y)
