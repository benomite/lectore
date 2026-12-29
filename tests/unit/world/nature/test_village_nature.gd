extends GutTest

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const DOOR_ROOM: float = 1.2

var world: SquareDressing


func before_each() -> void:
	var root: Control = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as SquareDressing
	await wait_physics_frames(2)


func _growth(kind: String) -> PaintedGroup:
	return world.garden.get_node(kind) as PaintedGroup


func test_every_door_is_reached_by_paving_so_the_child_sees_where_to_walk() -> void:
	for building: Node in world.find_children("*", "Building", true, false):
		var door: Vector3 = (building as Building).door().global_position
		assert_lt(world.ground.distance_to_paving(Vector2(door.x, door.z)), 0.0, "%s : un chemin mène à la porte" % building.name)


func test_the_painted_ground_receives_every_lane_of_the_village() -> void:
	var painted: ShaderMaterial = (world.get_node("Ground") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	assert_eq(painted.shader, VillageGround.SHADER)
	assert_eq(int(painted.get_shader_parameter(&"lane_count")), world.ground.lanes.size())
	assert_lte(world.ground.lanes.size(), VillageGround.MOST_LANES, "le shader ne connaît pas plus de chemins")


func test_wildflowers_grow_in_the_meadows_never_on_the_paving_nor_in_the_water() -> void:
	var flowers: PaintedGroup = _growth("Wildflowers")
	assert_eq(flowers.spots.size(), VillageGarden.WILDFLOWER_COUNT)
	for spot: Vector3 in flowers.spots:
		var at: Vector2 = Vector2(spot.x, spot.z)
		assert_true(world.ground.distance_to_paving(at) > 0.0 and VillagePlan.distance_to_water(at) > 0.0, "une fleur hors du pré en %s" % at)


func test_the_garden_is_the_same_at_every_visit() -> void:
	var again: VillageGarden = autofree(VillageGarden.new())
	again.grow(world.ground, [])
	var twin: VillageGarden = autofree(VillageGarden.new())
	twin.grow(world.ground, [])
	assert_eq((again.get_node("Wildflowers") as PaintedGroup).spots, (twin.get_node("Wildflowers") as PaintedGroup).spots)


func test_no_plant_stands_in_front_of_a_door() -> void:
	for building: Node in world.find_children("*", "Building", true, false):
		var door: Vector3 = (building as Building).door().global_position
		for growth: PaintedGroup in world.garden.growths:
			for spot: Vector3 in growth.spots:
				assert_gt(spot.distance_to(door), DOOR_ROOM, "%s devant la porte de %s" % [growth.name, building.name])


func test_a_tree_stops_the_postman_and_small_flowers_let_him_through() -> void:
	for kind: String in ["Lindens", "AppleTrees", "Hydrangeas"]:
		assert_gt(_growth(kind).find_children("*", "CollisionShape3D", true, false).size(), 0, "%s : on se cogne dedans" % kind)
	assert_eq(_growth("Wildflowers").find_children("*", "CollisionShape3D", true, false).size(), 0)
