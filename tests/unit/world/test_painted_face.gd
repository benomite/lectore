extends GutTest
## Le matériau « face peinte » (#170) : une peinture par sorte de face, projection triplanaire en espace
## monde (pas d'étirement), lumière en paliers aux ombres bleu-violet ; un `Building` peut s'en servir
## pour son volume ; l'aperçu le montre sur une maison, un toit et un arbre.

const BUILDING: PackedScene = preload("res://scenes/world/building.tscn")
const PREVIEW: PackedScene = preload("res://scenes/world/painted_face_preview.tscn")
const SHADER_PATH: String = "res://shaders/painted_face.gdshader"


func test_every_face_kind_carries_a_painted_texture() -> void:
	for kind: StringName in [PaintedFace.WALL, PaintedFace.ROOF, PaintedFace.GROUND, PaintedFace.FOLIAGE]:
		var mat: ShaderMaterial = PaintedFace.material(kind)
		assert_eq(mat.shader.resource_path, SHADER_PATH, "%s : le shader des faces peintes" % kind)
		assert_true(mat.get_shader_parameter(&"painting") is Texture2D, "%s : une peinture" % kind)
		assert_gt(float(mat.get_shader_parameter(&"tile_size")), 0.0, "%s : une échelle en mètres" % kind)


func test_a_given_painting_and_scale_replace_the_stand_in() -> void:
	var painting: Texture2D = load("res://assets/art/test/sol_chemin_v1.png") as Texture2D
	var mat: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, painting, 5.0)
	assert_eq(mat.get_shader_parameter(&"painting"), painting)
	assert_eq(float(mat.get_shader_parameter(&"tile_size")), 5.0)


func test_each_material_is_its_own() -> void:
	var a: ShaderMaterial = PaintedFace.material(PaintedFace.WALL)
	var b: ShaderMaterial = PaintedFace.material(PaintedFace.WALL)
	a.set_shader_parameter(&"tile_size", 9.0)
	assert_ne(float(b.get_shader_parameter(&"tile_size")), 9.0, "changer l'un ne change pas l'autre")


func test_shader_is_triplanar_in_world_space_with_stepped_blue_violet_light() -> void:
	var code: String = (load(SHADER_PATH) as Shader).code
	assert_true(code.contains("MODEL_MATRIX"), "la position vient du monde, pas des UV du maillage")
	assert_true(code.contains("p.zy") and code.contains("p.xz") and code.contains("p.xy"), "trois projections")
	assert_true(code.contains("void light()"), "lumière écrite à la main, pas de dégradé PBR")
	assert_true(code.contains("floor("), "lumière en paliers")
	assert_true(code.contains("ambient_light_disabled"), "l'ombre est la couleur de l'ombre, pas l'ambiance")
	assert_true(code.contains("shadow_color : source_color = vec4(0.52, 0.48, 0.78"), "ombre bleu-violet par défaut")


func test_building_draws_its_volume_when_painted() -> void:
	var building: Building = BUILDING.instantiate() as Building
	building.painted_volume = true
	add_child_autofree(building)
	for part: String in ["Walls", "Roof"]:
		var mesh: MeshInstance3D = building.get_node(part) as MeshInstance3D
		var mat: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
		assert_not_null(mat, "%s : un matériau peint" % part)
		assert_eq(mat.shader.resource_path, SHADER_PATH)
		assert_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "%s est dessiné" % part)


func test_building_keeps_an_invisible_volume_by_default() -> void:
	var building: Building = BUILDING.instantiate() as Building
	add_child_autofree(building)
	for part: String in ["Walls", "Roof"]:
		var mesh: MeshInstance3D = building.get_node(part) as MeshInstance3D
		assert_null(mesh.get_surface_override_material(0), "%s sans matériau" % part)
		assert_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func test_building_volume_uses_its_own_paintings() -> void:
	var painting: Texture2D = load("res://assets/art/test/sol_chemin_v1.png") as Texture2D
	var building: Building = BUILDING.instantiate() as Building
	building.painted_volume = true
	building.wall_painting = painting
	add_child_autofree(building)
	var walls: ShaderMaterial = (building.get_node("Walls") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	assert_eq(walls.get_shader_parameter(&"painting"), painting)


func test_preview_paints_house_roof_and_tree_faces() -> void:
	var preview: Node = PREVIEW.instantiate()
	add_child_autofree(preview)
	await wait_process_frames(2)
	for path: String in ["Ground", "Tree/Foliage", "Tree/Trunk", "Shed/Walls", "Shed/Roof", "House/Walls", "House/Roof"]:
		var mesh: MeshInstance3D = preview.get_node(path) as MeshInstance3D
		var mat: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
		assert_not_null(mat, "%s : face peinte" % path)
		assert_eq(mat.shader.resource_path, SHADER_PATH, path)
	var sun: DirectionalLight3D = preview.get_node("Sun") as DirectionalLight3D
	assert_gt(-sun.global_transform.basis.z.x, 0.0, "le soleil éclaire de la gauche vers la droite")
