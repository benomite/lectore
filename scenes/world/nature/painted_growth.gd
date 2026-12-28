class_name PaintedGrowth
extends MultiMeshInstance3D

const SHADER: Shader = preload("res://shaders/painted_growth.gdshader")

var spots: Array[Vector3] = []


static func plant(painting: Texture2D, height: float, at: Array[Vector3], wind_reach: float, sizes: RandomNumberGenerator) -> PaintedGrowth:
	var growth: PaintedGrowth = PaintedGrowth.new()
	growth.spots = at
	growth.multimesh = MultiMesh.new()
	growth.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	growth.multimesh.mesh = _painted_card(painting, height, wind_reach)
	growth.multimesh.instance_count = at.size()
	for i: int in at.size():
		var grown: float = sizes.randf_range(0.82, 1.15)
		var mirrored: float = -1.0 if sizes.randf() < 0.5 else 1.0
		growth.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(grown * mirrored, grown, grown)), at[i]))
	return growth


static func _painted_card(painting: Texture2D, height: float, wind_reach: float) -> QuadMesh:
	var card: QuadMesh = QuadMesh.new()
	card.size = Vector2(height * painting.get_width() / painting.get_height(), height)
	card.center_offset = Vector3(0.0, height * 0.5, 0.0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"painting", painting)
	material.set_shader_parameter(&"wind_reach", wind_reach)
	card.material = material
	return card
