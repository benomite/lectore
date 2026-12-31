class_name Hill
extends RefCounted
## La hauteur du sol en tout point, lue dans hill.json (sculptee par tools/sculpt.py). La riviere est a la hauteur 0.

const RIVER_DEEP_ENOUGH: float = -0.25
const STEEPEST_WALK: float = 1.15

static var _heights: PackedFloat32Array
static var _origin: Vector2
static var _step: float
static var _columns: int
static var _rows: int
static var _river: PackedVector2Array


static func load_once() -> void:
	if not _heights.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://land/hill.json"))
	_heights = PackedFloat32Array(data["heights"])
	_origin = Vector2(data["origin"][0], data["origin"][1])
	_step = data["step"]
	_columns = int(data["columns"])
	_rows = int(data["rows"])
	for spot: Array in data["river"]:
		_river.append(Vector2(spot[0], spot[1]))


static func height(x: float, z: float) -> float:
	load_once()
	var across: float = clampf((x - _origin.x) / _step, 0.0, _columns - 1.001)
	var along: float = clampf((z - _origin.y) / _step, 0.0, _rows - 1.001)
	var i: int = int(across)
	var j: int = int(along)
	var near_row: float = lerpf(_heights[j * _columns + i], _heights[j * _columns + i + 1], across - i)
	var far_row: float = lerpf(_heights[(j + 1) * _columns + i], _heights[(j + 1) * _columns + i + 1], across - i)
	return lerpf(near_row, far_row, along - j)


static func ground(at: Vector3) -> Vector3:
	return Vector3(at.x, height(at.x, at.z), at.z)


static func is_river(at: Vector3) -> bool:
	return height(at.x, at.z) < RIVER_DEEP_ENOUGH


static func river_way(at: Vector3) -> Vector3:
	load_once()
	var nearest: int = 0
	for i: int in _river.size() - 1:
		if _river[i].distance_squared_to(Vector2(at.x, at.z)) < _river[nearest].distance_squared_to(Vector2(at.x, at.z)):
			nearest = i
	var way: Vector2 = (_river[nearest + 1] - _river[nearest]).normalized()
	return Vector3(way.x, 0.0, way.y)


static func inside(at: Vector3) -> bool:
	load_once()
	return at.x > _origin.x + 3.0 and at.x < _origin.x + (_columns - 1) * _step - 3.0 and at.z > _origin.y + 3.0 and at.z < _origin.y + (_rows - 1) * _step - 3.0


## Ou une ligne droite entre dans la terre ; Vector3.INF si elle passe.
static func where_it_digs(a: Vector3, b: Vector3, tolerance: float) -> Vector3:
	var samples: int = maxi(4, int(a.distance_to(b) * 3.0))
	for i: int in range(1, samples):
		var spot: Vector3 = a.lerp(b, float(i) / samples)
		if spot.y < height(spot.x, spot.z) - tolerance:
			return spot
	return Vector3.INF


static func mesh() -> ArrayMesh:
	load_once()
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: Array[float] = _lines(_origin.x, _columns)
	var along: Array[float] = _lines(_origin.y, _rows)
	for z: float in along:
		for x: float in across:
			var here: float = height(x, z)
			var slope: float = Vector2(height(x + 0.5, z) - height(x - 0.5, z), height(x, z + 0.5) - height(x, z - 0.5)).length()
			tool.set_color(_tint(here, slope, x, z))
			tool.add_vertex(Vector3(x, here, z))
	var wide: int = across.size()
	for j: int in along.size() - 1:
		for i: int in wide - 1:
			var a: int = j * wide + i
			for index: int in [a, a + 1, a + wide, a + 1, a + wide + 1, a + wide]:
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


## Le sol se prolonge au-dela du lieu, a larges mailles : on n'en voit jamais le bord.
static func _lines(first: float, count: int) -> Array[float]:
	var lines: Array[float] = []
	for beyond: float in [80.0, 50.0, 25.0, 10.0]:
		lines.append(first - beyond)
	for i: int in count:
		lines.append(first + i * _step)
	for beyond: float in [10.0, 25.0, 50.0, 80.0]:
		lines.append(first + (count - 1) * _step + beyond)
	return lines


static func _tint(here: float, slope: float, x: float, z: float) -> Color:
	var wash: float = 0.5 + 0.5 * sin(x * 0.55 + 1.7 * sin(z * 0.31)) * cos(z * 0.47 + sin(x * 0.23))
	var tint: Color = Color("93ad66").lerp(Color("bdb673"), clampf(here / 8.0, 0.0, 1.0)).lerp(Color("ad9a5e"), wash * 0.45)
	tint = tint.lerp(Color("a8835a"), smoothstep(0.75, 1.5, slope))
	return tint.lerp(Color("8c7d5c"), smoothstep(0.35, -0.2, here))
