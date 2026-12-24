extends GutTest
## #174 : vent dans le feuillage, feuilles qui dérivent, lumière qui bouge — pièces réutilisables
## et scène d'aperçu.

const PREVIEW: PackedScene = preload("res://scenes/world/life/life_preview.tscn")


func _ball(color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = SphereMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	return m


func test_sway_goes_on_any_mesh_by_script_and_keeps_its_color() -> void:
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	var mesh: MeshInstance3D = _ball(Palette.OCHRE)
	root.add_child(mesh)
	var sway := FoliageSway.new()
	sway.targets = [mesh]
	root.add_child(sway)
	var mat: ShaderMaterial = mesh.material_override as ShaderMaterial
	assert_not_null(mat, "le maillage porte maintenant le matériau de vent")
	assert_eq(mat.shader.resource_path, "res://shaders/foliage_sway.gdshader")
	assert_eq(mat.get_shader_parameter("albedo"), Palette.OCHRE)


func test_sway_without_targets_takes_every_mesh_of_the_parent() -> void:
	var tree: Node3D = Node3D.new()
	add_child_autofree(tree)
	var a: MeshInstance3D = _ball(Palette.LINDEN)
	var b: MeshInstance3D = _ball(Palette.LINDEN)
	tree.add_child(a)
	tree.add_child(b)
	tree.add_child(FoliageSway.new())
	assert_true(a.material_override is ShaderMaterial)
	assert_true(b.material_override is ShaderMaterial)


func test_sway_by_material_alone() -> void:
	var mat: ShaderMaterial = FoliageSway.make_material(Palette.TERRACOTTA)
	assert_eq(mat.get_shader_parameter("albedo"), Palette.TERRACOTTA)
	assert_not_null(mat.shader)


func test_sway_time_moves_the_material() -> void:
	var tree: Node3D = Node3D.new()
	add_child_autofree(tree)
	var mesh: MeshInstance3D = _ball(Palette.LINDEN)
	tree.add_child(mesh)
	var sway := FoliageSway.new()
	sway.auto_advance = false
	tree.add_child(sway)
	var mat: ShaderMaterial = mesh.material_override as ShaderMaterial
	var before: float = mat.get_shader_parameter("sway_time")
	sway.advance(2.5)
	assert_almost_eq(float(mat.get_shader_parameter("sway_time")), before + 2.5, 0.0001)


func test_sway_anchors_the_bottom_of_the_mesh() -> void:
	var tree: Node3D = Node3D.new()
	add_child_autofree(tree)
	var mesh: MeshInstance3D = _ball(Palette.LINDEN)
	tree.add_child(mesh)
	tree.add_child(FoliageSway.new())
	var mat: ShaderMaterial = mesh.material_override as ShaderMaterial
	assert_almost_eq(float(mat.get_shader_parameter("anchor_y")), -0.5, 0.001)
	assert_almost_eq(float(mat.get_shader_parameter("reach")), 1.0, 0.001)


func test_leaves_drift_and_stay_in_their_box() -> void:
	var leaves: DriftingLeaves = autofree(DriftingLeaves.new())
	leaves.auto_advance = false
	add_child(leaves)
	var moved: int = 0
	for i: int in leaves.count:
		var a: Vector3 = leaves.leaf_position(i, 1.0)
		var b: Vector3 = leaves.leaf_position(i, 5.0)
		if a.distance_to(b) > 0.1:
			moved += 1
		assert_true(absf(b.x) <= leaves.area.x * 0.5 + 0.4, "x dans la boîte")
		assert_true(absf(b.y) <= leaves.area.y * 0.5 + 0.001, "y dans la boîte")
	assert_eq(moved, leaves.count, "chaque feuille a bougé en 4 s")
	var first: Vector3 = leaves.leaf_position(0, leaves.time)
	leaves.advance(4.0)
	assert_eq(leaves.time, 4.0)
	assert_ne(leaves.leaf_position(0, leaves.time), first)


func test_light_drifts_but_the_sun_stays_warm_and_on_the_left() -> void:
	var sun: DirectionalLight3D = autofree(DirectionalLight3D.new())
	sun.rotation_degrees = Vector3(-40.0, -75.0, 0.0)
	sun.light_color = Color("#FFD9A0")
	add_child(sun)
	var light: MovingLight = autofree(MovingLight.new())
	light.sun = sun
	light.auto_advance = false
	add_child(light)
	var start: Vector3 = sun.rotation
	light.advance(light.drift_period * 0.25)
	assert_ne(sun.rotation, start, "le soleil a glissé")
	assert_true(absf(rad_to_deg(sun.rotation.y - start.y)) <= light.drift_degrees + 0.01)
	assert_eq(sun.light_color, Color("#FFD9A0"))
	# La lumière vient toujours de la gauche : elle voyage vers +x.
	assert_gt((-sun.global_transform.basis.z).x, 0.5)


func test_clouds_are_a_blue_violet_multiply_that_slides() -> void:
	var light: MovingLight = autofree(MovingLight.new())
	light.auto_advance = false
	add_child(light)
	var plane: MeshInstance3D = light.get_node("CloudShadows") as MeshInstance3D
	assert_not_null(plane)
	var mat: ShaderMaterial = plane.material_override as ShaderMaterial
	var c: Color = mat.get_shader_parameter("shadow_color")
	assert_gt(c.b, c.r, "ombre bleu-violet")
	assert_gt(c.b, c.g)
	var t0: float = mat.get_shader_parameter("cloud_time")
	light.advance(3.0)
	assert_gt(float(mat.get_shader_parameter("cloud_time")), t0)


func test_preview_two_moments_differ_in_foliage_leaves_and_light() -> void:
	var scene: Variant = PREVIEW.instantiate()
	add_child_autofree(scene as Node)
	var blob_mat: ShaderMaterial = scene.sway.materials[0]
	var sway_a: float = blob_mat.get_shader_parameter("sway_time")
	var leaf_a: Vector3 = scene.leaves.leaf_position(0, scene.leaves.time)
	var sun: DirectionalLight3D = scene.get_node("Sun") as DirectionalLight3D
	var rot_a: Vector3 = sun.rotation
	var cloud_a: float = scene.light.cloud_material.get_shader_parameter("cloud_time")
	scene.advance(5.0)
	assert_ne(float(blob_mat.get_shader_parameter("sway_time")), sway_a, "feuillage")
	assert_ne(scene.leaves.leaf_position(0, scene.leaves.time), leaf_a, "feuilles")
	assert_ne(sun.rotation, rot_a, "soleil")
	assert_ne(float(scene.light.cloud_material.get_shader_parameter("cloud_time")), cloud_a, "nuages")
