extends GutTest

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const LEVEL_ACROSS: float = 0.12
const HALF_A_STREET: float = 1.2
const WET_ENOUGH_TO_SKIP: float = 2.5
const FACES_ITS_STREET_WITHIN: float = 9.0
const HEART_OF_THE_VILLAGE: float = 20.0
const NEIGHBOURHOOD: float = 12.0
const FOOT_OF_A_WALL: float = 0.08
const NO_DAYLIGHT_UNDER: float = 0.16
const STAGE_IN_FRONT_OF_A_DOOR: Rect2 = Rect2(-2.6, 0.0, 6.2, 8.0)


func _buildings() -> Dictionary:
	var fronts: Dictionary = {}
	for house: String in VillagePlan.HOUSES:
		var plan: Vector3 = VillagePlan.HOUSES[house]
		fronts[house] = [Vector2(plan.x, plan.y), plan.z]
	for i: int in SquareScenery.ROADSIDE_HOUSES.size():
		var spot: Vector4 = SquareScenery.ROADSIDE_HOUSES[i]
		fronts["RoadsideHouse%d" % i] = [Vector2(spot.x, spot.y), spot.z]
	return fronts


func test_every_house_looks_at_a_street_or_at_the_square() -> void:
	var village: Node = SCENE.instantiate()
	add_child_autofree(village)
	var ground: VillageGround = (village.find_child("PostOfficeSquare", true, false) as SquareDressing).ground
	var fronts: Dictionary = _buildings()
	for house: String in fronts:
		var way: Vector2 = Vector2(sin(fronts[house][1]), cos(fronts[house][1]))
		var reached: bool = false
		var ahead: float = 1.0
		while ahead <= FACES_ITS_STREET_WITHIN and not reached:
			reached = ground.distance_to_paving(fronts[house][0] + way * ahead) <= 0.0
			ahead += 0.25
		assert_true(reached, house)


func test_no_mailbox_stands_between_us_and_the_easel_of_an_exercise() -> void:
	var village: Node = SCENE.instantiate()
	add_child_autofree(village)
	var mailboxes: Array[Node] = village.find_children("LaneMailbox", "", true, false)
	assert_gt(mailboxes.size(), 0)
	for house: String in VillagePlan.HOUSES:
		var plan: Vector3 = VillagePlan.HOUSES[house]
		var front: Transform3D = Transform3D(Basis(Vector3.UP, plan.z), Vector3(plan.x, 0.0, plan.y))
		for mailbox: Node3D in mailboxes:
			var spot: Vector3 = front.affine_inverse() * mailbox.global_position
			assert_false(STAGE_IN_FRONT_OF_A_DOOR.has_point(Vector2(spot.x, spot.z)), "%s devant %s" % [spot, house])


func test_no_street_leans_to_one_side() -> void:
	for street_name: String in VillagePlan.STREETS:
		var line: PackedVector2Array = VillagePlan.street(street_name)
		for i: int in range(1, line.size() - 1):
			if VillagePlan.distance_to_water(line[i]) < WET_ENOUGH_TO_SKIP:
				continue
			var across: Vector2 = (line[i + 1] - line[i - 1]).normalized().orthogonal() * HALF_A_STREET
			var lean: float = absf(VillageRelief.height_at(line[i] + across) - VillageRelief.height_at(line[i] - across))
			assert_lt(lean, LEVEL_ACROSS, "%s en %s" % [street_name, line[i]])


func test_the_farm_lies_outside_the_village_among_its_trees_and_its_wheat() -> void:
	var fronts: Dictionary = _buildings()
	var farm: Vector2 = fronts["HouseE"][0]
	assert_gt(farm.distance_to(VillagePlan.SQUARE_CENTRE), HEART_OF_THE_VILLAGE)
	for house: String in fronts:
		if house != "HouseE":
			assert_gt(farm.distance_to(fronts[house][0]), NEIGHBOURHOOD, house)
	assert_lt(farm.distance_to(VillageGarden.WHEAT_FIELD.get_center()), HEART_OF_THE_VILLAGE)


func test_the_crown_of_every_tree_is_made_of_leaves_all_around() -> void:
	for species: Dictionary in [LeafyTree.LINDEN, LeafyTree.POPLAR, LeafyTree.WILLOW, LeafyTree.APPLE_TREE]:
		var tree: ArrayMesh = LeafyTree.grown(species)
		var bounds: AABB = tree.get_aabb()
		assert_gt(minf(bounds.size.x, bounds.size.z) / maxf(bounds.size.x, bounds.size.z), 0.75, "aussi épais que large")
		assert_almost_eq(bounds.end.y, species["height"], 0.6)
		assert_eq((tree.surface_get_material(1) as ShaderMaterial).shader, LeafyTree.LEAVES)


func _widest_gap_under(building: Node3D) -> float:
	var widest: float = -INF
	for mesh: MeshInstance3D in KitModel.meshes(building):
		var to_building: Transform3D = building.global_transform.affine_inverse() * mesh.global_transform
		for corner: Vector3 in mesh.mesh.get_faces():
			var foot: Vector3 = to_building * corner
			if foot.y < FOOT_OF_A_WALL:
				var here: Vector3 = building.global_transform * foot
				widest = maxf(widest, here.y - VillageRelief.height_at(Vector2(here.x, here.z)))
	return widest


func test_no_building_floats_above_the_slope_it_stands_on() -> void:
	var village: Node = SCENE.instantiate()
	add_child_autofree(village)
	var scenery: SquareScenery = village.find_child("Scenery", true, false) as SquareScenery
	var buildings: Array[Node] = village.find_children("*", "Building", true, false)
	buildings.append_array(scenery.street_houses + scenery.faraway_houses + [scenery.church] + scenery.garden_walls)
	assert_gt(buildings.size(), 30)
	for building: Node in buildings:
		assert_lt(_widest_gap_under(building as Node3D), NO_DAYLIGHT_UNDER, String(building.name))
