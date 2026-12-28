class_name PaintedGroup
extends MultiMeshInstance3D

const SHADER: Shader = preload("res://shaders/painted_card.gdshader")
const SMALLEST: float = 0.82
const TALLEST: float = 1.15

var spots: Array[Vector3] = []


static func grown(painting: Texture2D, height: float, at: Array[Vector3], wind_reach: float, chance: RandomNumberGenerator) -> PaintedGroup:
	var transforms: Array[Transform3D] = []
	for spot: Vector3 in at:
		var size: float = chance.randf_range(SMALLEST, TALLEST)
		var mirrored: float = -1.0 if chance.randf() < 0.5 else 1.0
		transforms.append(Transform3D(Basis.from_scale(Vector3(size * mirrored, size, size)), spot))
	return _group(card(painting, height, wind_reach), at, transforms)


static func built(painting: Texture2D, height: float, at: Array[Vector3]) -> PaintedGroup:
	var transforms: Array[Transform3D] = []
	for spot: Vector3 in at:
		transforms.append(Transform3D(Basis.IDENTITY, spot))
	return _group(card(painting, height), at, transforms)


static func card(painting: Texture2D, height: float, wind_reach: float = 0.0) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(height * painting.get_width() / painting.get_height(), height)
	quad.center_offset = Vector3(0.0, height * 0.5, 0.0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"painting", painting)
	material.set_shader_parameter(&"wind_reach", wind_reach)
	quad.material = material
	return quad


static func _group(mesh: Mesh, at: Array[Vector3], transforms: Array[Transform3D]) -> PaintedGroup:
	var group: PaintedGroup = PaintedGroup.new()
	group.spots = at
	group.multimesh = MultiMesh.new()
	group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	group.multimesh.mesh = mesh
	group.multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		group.multimesh.set_instance_transform(i, transforms[i])
	return group
