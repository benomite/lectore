extends GutTest

const LONGEST_SOLID: float = 16.0

var _square: SquareDressing


func before_each() -> void:
	_square = (load("res://scenes/world/post_office_square.tscn") as PackedScene).instantiate() as SquareDressing
	_square.with_life = false
	add_child_autofree(_square)
	await wait_physics_frames(2)


func test_no_invisible_wall_stands_across_the_countryside() -> void:
	for solid: CollisionShape3D in _square.find_children("*", "CollisionShape3D", true, false):
		if solid.get_parent() is StaticBody3D and solid.shape is BoxShape3D:
			var size: Vector3 = (solid.shape as BoxShape3D).size
			assert_lt(maxf(size.x, size.z), LONGEST_SOLID, "%s" % solid.get_path())


func test_the_wall_the_gates_and_the_water_fences_leave_no_hole_around_the_village() -> void:
	var line: PackedVector2Array = Enclosure.outline(VillagePlan.enclosure)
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
			var floats_at: float = maxf(VillageRelief.height_at(spot), VillageRelief.RIVER_LEVEL - 0.6)
			probe.transform.origin = Vector3(spot.x, floats_at + 0.7, spot.y)
			assert_false(_square.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty(), "%s" % spot)


func test_a_gate_stands_across_each_road_that_leaves_the_village() -> void:
	assert_eq(_square.enclosure.gates.size(), (VillagePlan.map["roads_out"] as Array).size())
	for road: Array in VillagePlan.map["roads_out"]:
		var line: PackedVector2Array = VillagePlan.curved(VillagePlan.points(road), 12)
		var crosses: bool = _square.enclosure.gates.any(func(gate: FieldGate) -> bool:
			var middle: Vector3 = gate.to_global(Vector3(2.0, 0.0, 0.0))
			return MillPlan.distance_to_line(Vector2(middle.x, middle.z), line) < 1.0)
		assert_true(crosses, "%s" % [road])
