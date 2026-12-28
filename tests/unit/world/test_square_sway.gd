extends GutTest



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


