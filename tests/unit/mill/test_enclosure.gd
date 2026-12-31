extends GutTest

const LONGEST_SOLID: float = 14.0
const PUSHED_FOR: int = 50

var _mill: MillScene


func before_each() -> void:
	_mill = (load("res://scenes/mill/mill.tscn") as PackedScene).instantiate() as MillScene
	_mill.save_dir = ""
	add_child_autofree(_mill)
	await wait_physics_frames(2)


func test_no_invisible_wall_stands_across_the_countryside() -> void:
	for solid: CollisionShape3D in _mill.bank.find_children("*", "CollisionShape3D", true, false):
		if solid.shape is BoxShape3D:
			var size: Vector3 = (solid.shape as BoxShape3D).size
			assert_lt(maxf(size.x, size.z), LONGEST_SOLID, "%s" % solid.get_path())


func test_the_wall_the_gate_and_the_water_fences_leave_no_hole_around_the_meadow() -> void:
	var line: PackedVector2Array = Enclosure.outline(MillPlan.enclosure)
	line.append(line[0])
	var body: CylinderShape3D = CylinderShape3D.new()
	body.radius = 0.35
	body.height = 1.2
	var probe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	probe.shape = body
	probe.collision_mask = Solids.FURNITURE
	for i: int in line.size() - 1:
		for step: int in ceili(line[i].distance_to(line[i + 1]) / 0.4):
			var spot: Vector2 = line[i].move_toward(line[i + 1], step * 0.4)
			var floats_at: float = maxf(MillRelief.height_at(spot), MillRelief.RIVER_LEVEL - 0.6)
			probe.transform.origin = Vector3(spot.x, floats_at + 0.7, spot.y)
			assert_false(_mill.bank.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty(), "%s" % spot)


func test_the_river_is_fenced_where_it_enters_and_where_it_leaves() -> void:
	var fences: Array[Node] = _mill.bank.enclosure.get_children().filter(func(piece: Node) -> bool: return piece is WaterFence)
	assert_eq(fences.size(), 2)


func test_the_closed_gate_holds_and_answers_whoever_pushes_it() -> void:
	var walker: Postman = _mill.postman()
	assert_false(_mill.bank.enclosure.gates[0].is_open())
	walker.global_position = MillRelief.on_ground(Vector2(-7.0, 20.3))
	walker.controlled = false
	walker.walk_direction = Vector3.BACK
	await wait_physics_frames(PUSHED_FOR)
	assert_true(MillPlan.is_in_the_meadow(Vector2(walker.global_position.x, walker.global_position.z)))
	assert_eq(_mill.curiosities.at_hand(walker.global_position).kind, &"field_gate")
