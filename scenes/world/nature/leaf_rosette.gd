class_name LeafRosette
extends RefCounted

const LEAVES: Shader = preload("res://shaders/leaves.gdshader")
const CABBAGE: Array[Dictionary] = [
	{"leaves": 7, "length": 0.3, "width": 0.3, "lean": 1.25},
	{"leaves": 7, "length": 0.27, "width": 0.28, "lean": 0.85},
	{"leaves": 6, "length": 0.25, "width": 0.24, "lean": 0.45},
	{"leaves": 5, "length": 0.23, "width": 0.2, "lean": 0.16},
]
const CARROT_TOP: Array[Dictionary] = [
	{"leaves": 5, "length": 0.4, "width": 0.24, "lean": 0.75},
	{"leaves": 5, "length": 0.46, "width": 0.24, "lean": 0.35},
	{"leaves": 3, "length": 0.48, "width": 0.22, "lean": 0.1},
]
const PIECES: int = 4
const CURL: float = 0.55
const GOLDEN_TURN: float = 2.39996


static func grown(rings: Array[Dictionary], painting: Texture2D) -> ArrayMesh:
	var plant: SurfaceTool = SurfaceTool.new()
	plant.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in rings.size():
		for leaf: int in rings[ring]["leaves"]:
			_add_leaf(plant, rings[ring], TAU * leaf / int(rings[ring]["leaves"]) + ring * GOLDEN_TURN)
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = LEAVES
	paint.set_shader_parameter(&"painting", painting)
	plant.set_material(paint)
	return plant.commit()


static func _add_leaf(plant: SurfaceTool, ring: Dictionary, turn: float) -> void:
	var outward: Vector3 = Vector3(sin(turn), 0.0, cos(turn))
	var across: Vector3 = outward.cross(Vector3.UP) * float(ring["width"]) * 0.5
	var from: Vector3 = Vector3.ZERO
	for piece: int in PIECES:
		var lean: float = float(ring["lean"]) * (1.0 - CURL + 2.0 * CURL * piece / PIECES)
		var to: Vector3 = from + (outward * sin(lean) + Vector3.UP * cos(lean)) * float(ring["length"]) / PIECES
		var low: float = 1.0 - float(piece) / PIECES
		var high: float = 1.0 - float(piece + 1) / PIECES
		var skyward: Vector3 = (Vector3.UP + outward * 0.5).normalized()
		for corner: Array in [
			[from - across, Vector2(0.0, low)], [to - across, Vector2(0.0, high)], [to + across, Vector2(1.0, high)],
			[from - across, Vector2(0.0, low)], [to + across, Vector2(1.0, high)], [from + across, Vector2(1.0, low)],
		]:
			plant.set_color(Color.WHITE)
			plant.set_normal(skyward)
			plant.set_uv(corner[1])
			plant.add_vertex(corner[0])
		from = to
