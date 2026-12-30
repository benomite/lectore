class_name LeafyTree
extends RefCounted

const LEAVES: Shader = preload("res://shaders/leaves.gdshader")
const BARK: Texture2D = preload("res://assets/art/nature/ecorce_v1.png")
const FRUIT_SKIN: Texture2D = preload("res://assets/art/faces/wall_plaster_v1.png")
const APPLE_RED: Color = Color(0.92, 0.55, 0.45)
const BARK_LENGTH: float = 1.4
const LIMB_SIDES: int = 8
const LIMB_RINGS: int = 6
const ROOTS: int = 5
const GOLDEN_ANGLE: float = 2.39996
const HIDDEN_INSIDE: float = 0.72
const CORE_SHARE: float = 0.7
const OPAQUE_MIDDLE: Rect2 = Rect2(0.4, 0.4, 0.2, 0.2)
const DEEP_SHADE: Color = Color(0.68, 0.76, 0.72)
const SUNNY_SHADE: Color = Color(1.1, 1.06, 0.95)
const CORE_SHADE: Color = Color(0.5, 0.6, 0.52)
const CURTAIN_LOWEST: float = 0.9
const CURTAIN_FOLDS: Array[float] = [0.02, 0.25, 0.45, 1.0]
const BRANCH_THICKNESS: float = 0.28

const LINDEN: Dictionary = {
	"height": 6.4, "leaves": preload("res://assets/art/nature/feuillage_tilleul_v1.png"), "tuft": 1.15, "per_square_metre": 2.9,
	"trunk": 0.34, "fork": 2.0, "bend": 0.12, "fruits": 0,
	"tufts": [
		Vector4(0.0, 4.2, 0.0, 1.55), Vector4(1.5, 3.4, 0.3, 1.1), Vector4(0.5, 3.2, 1.5, 1.05), Vector4(-1.1, 3.35, 1.1, 1.1),
		Vector4(-1.5, 3.5, -0.4, 1.15), Vector4(-0.3, 3.3, -1.5, 1.05), Vector4(1.1, 3.55, -1.1, 1.1), Vector4(0.8, 4.9, 0.4, 1.0),
		Vector4(-0.7, 5.0, 0.3, 1.0), Vector4(0.1, 5.35, -0.3, 0.95),
	],
}
const POPLAR: Dictionary = {
	"height": 9.0, "leaves": preload("res://assets/art/nature/feuillage_peuplier_v1.png"), "tuft": 1.0, "per_square_metre": 3.0,
	"trunk": 0.26, "fork": 1.3, "bend": 0.05, "fruits": 0,
	"tufts": [
		Vector4(0.0, 1.9, 0.0, 0.7), Vector4(0.15, 2.9, 0.1, 0.95), Vector4(-0.12, 4.1, 0.0, 1.08), Vector4(0.1, 5.3, -0.1, 1.02),
		Vector4(-0.05, 6.4, 0.05, 0.88), Vector4(0.05, 7.4, 0.0, 0.68), Vector4(0.0, 8.2, 0.0, 0.45),
	],
}
const WILLOW: Dictionary = {
	"height": 6.0, "leaves": preload("res://assets/art/nature/feuillage_tilleul_v1.png"), "tuft": 1.0, "per_square_metre": 1.8,
	"curtain": preload("res://assets/art/nature/feuillage_saule_v1.png"), "curtain_width": 1.25, "curtains": 15,
	"trunk": 0.4, "fork": 2.1, "bend": 0.28, "fruits": 0,
	"tufts": [
		Vector4(0.0, 4.9, 0.0, 1.25), Vector4(1.7, 4.0, 0.4, 0.95), Vector4(0.3, 3.8, 1.75, 0.9), Vector4(-1.6, 4.1, 0.7, 0.95),
		Vector4(-1.0, 3.8, -1.45, 0.9), Vector4(0.9, 4.0, -1.5, 0.95),
	],
}
const APPLE_TREE: Dictionary = {
	"height": 4.0, "leaves": preload("res://assets/art/nature/feuillage_pommier_v1.png"), "tuft": 0.85, "per_square_metre": 4.6,
	"trunk": 0.2, "fork": 1.15, "bend": 0.3, "fruits": 16,
	"tufts": [
		Vector4(0.0, 2.75, 0.0, 0.95), Vector4(1.05, 2.3, 0.2, 0.72), Vector4(0.1, 2.2, 1.05, 0.72), Vector4(-1.0, 2.35, 0.3, 0.75),
		Vector4(-0.2, 2.3, -1.0, 0.72), Vector4(0.3, 3.3, 0.1, 0.65),
	],
}

var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _species: Dictionary
var _heart: Vector3


static func grown(species: Dictionary) -> ArrayMesh:
	return LeafyTree.new(species)._build()


func _init(species: Dictionary) -> void:
	_species = species
	_chance.seed = hash(species["height"])
	_heart = _middle_of_the_crown()


func _build() -> ArrayMesh:
	var tree: ArrayMesh = ArrayMesh.new()
	_wood().commit(tree)
	_foliage().commit(tree)
	if _species.has("curtain"):
		_curtains().commit(tree)
	if _species["fruits"] > 0:
		_fruits().commit(tree)
	return tree


func _middle_of_the_crown() -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for tuft: Vector4 in _species["tufts"]:
		sum += _centre(tuft)
	return sum / (_species["tufts"] as Array).size()


func _wood() -> SurfaceTool:
	var wood: SurfaceTool = _surface(KitPainter.painted_in_uv(BARK))
	var fork: Vector3 = Vector3(_species["bend"], _species["fork"], 0.0)
	var girth: float = _species["trunk"]
	_limb(wood, Vector3(0.0, -0.25, 0.0), fork, girth * 1.25, girth * 0.8, _species["bend"])
	for root: int in ROOTS:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * root / ROOTS + _chance.randf() * 0.6)
		_limb(wood, Vector3.UP * girth * 1.3, out * girth * 2.6 + Vector3.DOWN * 0.18, girth * 0.6, girth * 0.12, 0.05)
	for tuft: Vector4 in _species["tufts"]:
		_limb(wood, fork + Vector3.DOWN * 0.15, _centre(tuft), girth * 0.62, girth * BRANCH_THICKNESS, 0.18)
	return wood


func _limb(wood: SurfaceTool, from: Vector3, to: Vector3, thick: float, thin: float, bend: float) -> void:
	var way: Vector3 = (to - from).normalized()
	var across: Vector3 = way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var over: Vector3 = way.cross(across)
	var sag: Vector3 = across.rotated(way, _chance.randf() * TAU) * bend
	var length: float = from.distance_to(to)
	for ring: int in LIMB_RINGS:
		for side: int in LIMB_SIDES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var share: float = float(ring + corner.y) / LIMB_RINGS
				var turn: float = TAU * (side + corner.x) / LIMB_SIDES
				var out: Vector3 = across * cos(turn) + over * sin(turn)
				wood.set_normal(out)
				wood.set_uv(Vector2(float(side + corner.x) / LIMB_SIDES, share * length / BARK_LENGTH))
				wood.add_vertex(from.lerp(to, share) + sag * sin(share * PI) + out * lerpf(thick, thin, sqrt(share)))


func _foliage() -> SurfaceTool:
	var foliage: SurfaceTool = _surface(_leaves(_species["leaves"]))
	for tuft: Vector4 in _species["tufts"]:
		_fill_the_heart_of(foliage, tuft)
		for spot: Vector3 in _around(tuft):
			_lay_a_sprig(foliage, tuft, spot)
	return foliage


func _around(tuft: Vector4) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var count: int = ceili(4.0 * PI * tuft.w * tuft.w * _species["per_square_metre"])
	for i: int in count:
		var up: float = 1.0 - 2.0 * (i + 0.5) / count
		var turn: float = i * GOLDEN_ANGLE
		var out: Vector3 = Vector3(cos(turn) * sqrt(1.0 - up * up), up, sin(turn) * sqrt(1.0 - up * up))
		var spot: Vector3 = _centre(tuft) + out * tuft.w * _chance.randf_range(0.86, 1.04)
		if not _is_buried(spot, tuft):
			spots.append(spot)
	return spots


func _is_buried(spot: Vector3, own: Vector4) -> bool:
	return (_species["tufts"] as Array).any(func(other: Vector4) -> bool:
		return other != own and spot.distance_to(_centre(other)) < other.w * HIDDEN_INSIDE)


func _lay_a_sprig(foliage: SurfaceTool, tuft: Vector4, spot: Vector3) -> void:
	var out: Vector3 = (spot - _centre(tuft)).normalized()
	var facing: Vector3 = (out + Vector3(_chance.randf_range(-0.45, 0.45), _chance.randf_range(-0.2, 0.5), _chance.randf_range(-0.45, 0.45))).normalized()
	var right: Vector3 = facing.cross(Vector3.UP if absf(facing.y) < 0.95 else Vector3.RIGHT).normalized().rotated(facing, _chance.randf() * TAU)
	var up: Vector3 = facing.cross(right)
	var half: float = _species["tuft"] * _chance.randf_range(0.42, 0.58)
	_card(foliage, spot, right * half, up * half, _softly_round(tuft, spot), _shade_at(spot, out))


func _fill_the_heart_of(foliage: SurfaceTool, tuft: Vector4) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = tuft.w * CORE_SHARE
	ball.height = ball.radius * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var arrays: Array = ball.get_mesh_arrays()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		var spot: Vector3 = arrays[Mesh.ARRAY_VERTEX][index] + _centre(tuft)
		foliage.set_color(CORE_SHADE)
		foliage.set_normal(_softly_round(tuft, spot))
		foliage.set_uv(OPAQUE_MIDDLE.position + arrays[Mesh.ARRAY_TEX_UV][index] * OPAQUE_MIDDLE.size)
		foliage.add_vertex(spot)


func _curtains() -> SurfaceTool:
	var falling: SurfaceTool = _surface(_leaves(_species["curtain"]))
	for tuft: Vector4 in _species["tufts"]:
		for i: int in _species["curtains"]:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + _chance.randf() * 0.6) / _species["curtains"])
			_let_a_curtain_fall(falling, tuft, out, _chance.randf_range(0.55, 1.0))
	return falling


func _let_a_curtain_fall(falling: SurfaceTool, tuft: Vector4, out: Vector3, fullness: float) -> void:
	var right: Vector3 = Vector3.UP.cross(out).rotated(Vector3.UP, _chance.randf_range(-0.4, 0.4)) * _species["curtain_width"] * 0.5
	var low: float = lerpf(tuft.y, CURTAIN_LOWEST, fullness)
	var bends: Array[Vector3] = [
		_centre(tuft) + (out * 0.3 + Vector3.UP * 0.95) * tuft.w,
		_centre(tuft) + (out * 0.95 + Vector3.UP * 0.5) * tuft.w,
		_centre(tuft) + out * tuft.w * 1.2 + Vector3.DOWN * 0.3 * tuft.w,
		Vector3(tuft.x, low, tuft.z) + out * tuft.w * 1.25,
	]
	var shade: Color = _shade_at(bends[1], out)
	for i: int in bends.size() - 1:
		_curtain_length(falling, bends[i], bends[i + 1], right, Vector2(CURTAIN_FOLDS[i], CURTAIN_FOLDS[i + 1]), _softly_round(tuft, bends[mini(i + 1, 2)]), shade)


func _curtain_length(falling: SurfaceTool, top: Vector3, bottom: Vector3, right: Vector3, painted: Vector2, normal: Vector3, shade: Color) -> void:
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		falling.set_color(shade)
		falling.set_normal(normal)
		falling.set_uv(Vector2(corner.x, lerpf(painted.x, painted.y, corner.y)))
		falling.add_vertex(top.lerp(bottom, corner.y) + right * (corner.x * 2.0 - 1.0))


func _fruits() -> SurfaceTool:
	var skin: ShaderMaterial = KitPainter.painted_in_uv(FRUIT_SKIN)
	skin.set_shader_parameter(&"tint", APPLE_RED)
	var fruits: SurfaceTool = _surface(skin)
	var apple: SphereMesh = SphereMesh.new()
	apple.radius = 0.085
	apple.height = 0.16
	apple.radial_segments = 10
	apple.rings = 6
	var tufts: Array = _species["tufts"]
	for i: int in _species["fruits"]:
		var tuft: Vector4 = tufts[i % tufts.size()]
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * GOLDEN_ANGLE) + Vector3.UP * _chance.randf_range(-0.7, 0.35)
		fruits.append_from(apple, 0, Transform3D(Basis.IDENTITY, _centre(tuft) + out.normalized() * tuft.w * 1.16))
	return fruits


func _card(surface: SurfaceTool, middle: Vector3, right: Vector3, up: Vector3, normal: Vector3, shade: Color) -> void:
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		surface.set_color(shade)
		surface.set_normal(normal)
		surface.set_uv(Vector2(corner.x + 1.0, 1.0 - corner.y) * 0.5)
		surface.add_vertex(middle + right * corner.x + up * corner.y)


func _softly_round(tuft: Vector4, spot: Vector3) -> Vector3:
	return ((spot - _centre(tuft)).normalized() + (spot - _heart).normalized() * 0.7).normalized()


func _shade_at(spot: Vector3, out: Vector3) -> Color:
	var height: float = clampf((spot.y - _species["fork"]) / (_species["height"] - _species["fork"]), 0.0, 1.0)
	var light: float = clampf(height * 0.45 + (out.y * 0.5 + 0.5) * 0.55 + _chance.randf_range(-0.12, 0.12), 0.0, 1.0)
	return DEEP_SHADE.lerp(SUNNY_SHADE, light)


static func _centre(tuft: Vector4) -> Vector3:
	return Vector3(tuft.x, tuft.y, tuft.z)


static func _surface(material: Material) -> SurfaceTool:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


static func _leaves(painting: Texture2D) -> ShaderMaterial:
	var leaves: ShaderMaterial = ShaderMaterial.new()
	leaves.shader = LEAVES
	leaves.set_shader_parameter(&"painting", painting)
	return leaves
