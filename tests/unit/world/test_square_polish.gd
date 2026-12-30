extends GutTest

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")

var root: Control
var world: Node3D
var postman: Postman
var scenery: SquareScenery
var dressing: SquareDressing


func before_each() -> void:
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	scenery = world.get_node("Scenery") as SquareScenery
	dressing = world as SquareDressing
	await wait_physics_frames(3)


func _material(mesh: MeshInstance3D) -> ShaderMaterial:
	var mat: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
	if mat == null or mat.shader != PaintedFace.SHADER:
		return null
	return mat




func test_the_vegetable_bed_is_a_raised_bed_with_vegetables_in_it() -> void:
	var beds: Array[Node] = world.find_children("*", "VegetableBed", true, false)
	assert_gte(beds.size(), 1, "un carré de légumes sur la place")
	for node: Node in beds:
		var bed: VegetableBed = node as VegetableBed
		for border: String in ["BorderFront", "BorderBack", "BorderLeft", "BorderRight"]:
			assert_not_null(bed.get_node_or_null(border), "%s : un bord de bois" % border)
		assert_gte(bed.vegetables.size(), 6, "des légumes dans le bac")
		for vegetable: MeshInstance3D in bed.vegetables:
			var top: float = vegetable.position.y + vegetable.mesh.get_aabb().end.y
			assert_gt(top, bed.soil_top() + 0.15, "%s dépasse de la terre" % vegetable.name)
			assert_eq((vegetable.mesh.surface_get_material(0) as ShaderMaterial).shader, LeafRosette.LEAVES, "%s a ses feuilles" % vegetable.name)
		assert_not_null(_material(bed), "la terre est peinte")
		assert_almost_eq(bed.global_position.y, VillageRelief.height_at(Vector2(bed.global_position.x, bed.global_position.z)) + VegetableBed.HEIGHT * 0.5, 0.01, "le bac est posé sur le sol")
		assert_eq(bed.find_children("*", "StaticBody3D", true, false).size(), 1, "le facteur ne marche pas dans les légumes")


func test_the_postman_walks_around_the_vegetable_bed() -> void:
	var bed: VegetableBed = world.find_children("*", "VegetableBed", true, false)[0] as VegetableBed
	postman.controlled = false
	var basis: Basis = bed.global_basis
	var half_depth_on_z: float = absf(basis.x.z) * bed.size.x * 0.5 + absf(basis.z.z) * bed.size.y * 0.5
	postman.global_position = bed.global_position + Vector3(0.0, -bed.global_position.y, half_depth_on_z + 0.8)
	postman.walk_direction = Vector3(0.0, 0.0, -1.0)
	await wait_physics_frames(90)
	assert_gt(postman.global_position.z, bed.global_position.z, "le bac arrête le facteur")


func test_the_square_is_furnished_with_painted_benches_lamps_and_a_market_stall() -> void:
	assert_eq(scenery.benches.multimesh.instance_count, SquareScenery.BENCH_SPOTS.size(), "des bancs")
	assert_eq(scenery.lanterns.multimesh.instance_count, SquareScenery.LANTERN_SPOTS.size() + SquareScenery.ROAD_LANTERN_SPOTS.size(), "des lampadaires")
	assert_not_null(scenery.stall, "un étal")
	assert_not_null(scenery.fountain, "une fontaine")


func test_the_fountain_and_the_stall_stay_off_the_paths_to_the_doors() -> void:
	for body: Node3D in [scenery.fountain, scenery.stall]:
		for building: Node in world.find_children("*", "Building", true, false):
			var door: Vector3 = (building as Building).door().global_position
			assert_gt(Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(door.x, door.z)), 3.0, "%s ne barre pas la porte de %s" % [body.name, building.name])


func test_villager_birds_and_light_live_on_the_square() -> void:
	assert_not_null(dressing.villager, "un villageois")
	assert_gt(dressing.flock.birds.size(), 0, "des moineaux")
	assert_eq(dressing.light.sun, world.get_node("Sun"), "la lumière bouge le soleil de la place")
	var start: float = dressing.villager.offset
	dressing.villager.step(2.0)
	assert_ne(dressing.villager.offset, start, "le villageois avance")
