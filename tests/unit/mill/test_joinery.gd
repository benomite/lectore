extends GutTest


func _reach_of_the_paint(made: MeshInstance3D) -> Vector2:
	var spread := Rect2()
	var painted: PackedVector2Array = made.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	spread.position = painted[0]
	for at: Vector2 in painted:
		spread = spread.expand(at)
	return spread.size


func test_the_veins_run_along_a_beam_whichever_way_it_lies_as_no_painter_draws_them_across() -> void:
	for to: Vector3 in [Vector3(3.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, 3.0)]:
		var beam: MeshInstance3D = autofree(Joinery.of(Joinery.WOOD, Joinery.OAK).beam(Vector3.ZERO, to, 0.2).built("Beam"))
		var reach: Vector2 = _reach_of_the_paint(beam)
		assert_almost_eq(reach.y, 3.0, 0.01, "les veines suivent la longueur")
		assert_lt(reach.x, 0.3)


func test_the_veins_run_along_the_longest_side_of_a_board() -> void:
	var board: MeshInstance3D = autofree(Joinery.of(Joinery.WOOD, Joinery.OAK).board(Vector3(2.0, 0.05, 0.3), Vector3.ZERO).built("Board"))
	assert_almost_eq(_reach_of_the_paint(board).y, 2.0, 0.01)


func test_the_veins_wrap_around_a_pole_without_being_stretched() -> void:
	var pole: MeshInstance3D = autofree(Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3.ZERO, Vector3(2.0, 0.0, 0.0), 0.1).built("Pole"))
	var reach: Vector2 = _reach_of_the_paint(pole)
	assert_almost_eq(reach.y, 2.0, 0.01)
	assert_almost_eq(reach.x, TAU * 0.1, 0.15)


func test_stone_keeps_its_own_painting_since_it_has_no_veins() -> void:
	var stone: MeshInstance3D = autofree(Joinery.of(Joinery.STONE, Joinery.CREAM).board(Vector3.ONE, Vector3.ZERO).built("Stone"))
	assert_false((stone.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"painted_along_the_grain"))
