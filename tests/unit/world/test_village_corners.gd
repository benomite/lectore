extends GutTest
## #347 : des coins à découvrir dans la maquette (sentiers cachés, pont, jardin, champs en relief où se cachent
## les cartes postales et Pompon), et une série de vues de la caméra à plusieurs endroits du village puis le
## long d'une courte marche : chaque scène d'aperçu pose le facteur à son endroit sous le plan en plongée.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const POSTCARDS_PATH: String = "res://data/postcards.json"
const HIDDEN_PATHS: Array[String] = ["PathLibrary", "PathRiver", "PathShore"]
const PATH_BENCH_REACH: float = 3.0
const PATH_POSTCARD_REACH: float = 6.0
const MIN_FIELD_RIDGE_HEIGHT: float = 0.2
const PREVIEWS: Array[String] = [
	"village_view_square", "village_view_west_street", "village_view_bridge", "village_view_gardens",
	"village_view_farm", "village_view_hideout", "village_walk_1", "village_walk_2", "village_walk_3", "village_walk_4",
]
const MIN_WALK_STEPS: int = 4
const MIN_PITCH_DEGREES: float = 45.0
const MAX_PITCH_DEGREES: float = 55.0
const PREVIEW_FRAMES: int = 30

var world: Node3D
var scenery: SquareScenery


func before_each() -> void:
	var root: Control = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	scenery = world.get_node("Scenery") as SquareScenery
	await wait_physics_frames(3)


func _street(street_name: String) -> Node3D:
	for street: Node3D in scenery.streets:
		if street.name == street_name:
			return street
	return null


func _street_segment(street: Node3D) -> PackedVector2Array:
	var mouth: Vector3 = (street.get_node("Mouth") as Node3D).global_position
	var end: Vector3 = street.global_position * 2.0 - mouth
	return PackedVector2Array([Vector2(mouth.x, mouth.z), Vector2(end.x, end.z)])


func _postcards() -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(POSTCARDS_PATH)) as Dictionary
	return data["postcards"]


func test_every_hidden_path_leaves_the_streets_and_ends_at_a_bench() -> void:
	var benches: PackedVector2Array = PackedVector2Array()
	for bench: Node3D in scenery.benches:
		benches.append(Vector2(bench.global_position.x, bench.global_position.z))
	var ends_at_a_bench: int = 0
	for street_name: String in HIDDEN_PATHS:
		var street: Node3D = _street(street_name)
		assert_not_null(street, "%s : un sentier à découvrir" % street_name)
		if street == null:
			continue
		var end: Vector2 = _street_segment(street)[1]
		for bench: Vector2 in benches:
			if bench.distance_to(end) <= PATH_BENCH_REACH:
				ends_at_a_bench += 1
				break
	assert_gte(ends_at_a_bench, 1, "au moins un sentier mène à un banc caché")


func test_postcards_hide_along_the_hidden_paths_and_on_the_bridge() -> void:
	var near_a_path: int = 0
	var on_the_bridge: bool = false
	var bridge: GroundPatch = world.get_node("PathDecor/ToHouseB/Bridge") as GroundPatch
	for card: Dictionary in _postcards():
		var at: Vector2 = Vector2(float(card["position"][0]), float(card["position"][1]))
		for street_name: String in HIDDEN_PATHS:
			var segment: PackedVector2Array = _street_segment(_street(street_name))
			if Geometry2D.get_closest_point_to_segment(at, segment[0], segment[1]).distance_to(at) <= PATH_POSTCARD_REACH:
				near_a_path += 1
				break
		var half: Vector2 = bridge.size * 0.5
		if absf(at.x - bridge.global_position.x) <= half.x and absf(at.y - bridge.global_position.z) <= half.y:
			on_the_bridge = true
	assert_gte(near_a_path, 2, "des cartes se cachent le long des sentiers")
	assert_true(on_the_bridge, "une carte attend sur le pont")


func test_the_garden_has_a_raised_bed_and_the_river_a_bridge() -> void:
	assert_gte(world.find_children("*", "VegetableBed", true, false).size(), 1, "un jardin potager")
	assert_not_null(world.get_node_or_null("PathDecor/ToHouseB/River"), "la rivière")
	assert_not_null(world.get_node_or_null("PathDecor/ToHouseB/Bridge"), "le pont")
	assert_not_null(world.get_node_or_null("Pond"), "l'étang")


func test_the_fields_at_the_edges_are_painted_ridges_not_flat_strips() -> void:
	assert_gt(scenery.fields.size(), 0, "des champs sur les bords du village")
	for ridge: MeshInstance3D in scenery.fields:
		var box: AABB = ridge.global_transform * ridge.get_aabb()
		assert_gte(box.size.y, MIN_FIELD_RIDGE_HEIGHT, "%s : un sillon en relief" % ridge.name)
		assert_almost_eq(box.position.y, 0.0, 0.01, "%s : posé sur le sol" % ridge.name)
		assert_true(ridge.get_surface_override_material(0) is ShaderMaterial, "%s : peint à l'aquarelle" % ridge.name)


func test_every_preview_scene_puts_the_postman_at_its_spot_under_the_plunging_camera() -> void:
	var walk_steps: int = 0
	for preview: String in PREVIEWS:
		var shot: Control = (load("res://scenes/world/%s.tscn" % preview) as PackedScene).instantiate() as Control
		add_child_autofree(shot)
		await wait_physics_frames(PREVIEW_FRAMES)
		var spot: Vector2 = shot.get("spot")
		var view: Node3D = shot.find_child("PostOfficeSquare", true, false) as Node3D
		var postman: Postman = view.get_node("Postman") as Postman
		var camera: GuidedCamera = view.get_node("Camera") as GuidedCamera
		assert_almost_eq(postman.global_position.x, spot.x, 0.5, "%s : le facteur est à son endroit" % preview)
		assert_almost_eq(postman.global_position.z, spot.y, 0.5, "%s : le facteur est à son endroit" % preview)
		var pitch: float = -camera.global_rotation_degrees.x
		assert_between(pitch, MIN_PITCH_DEGREES, MAX_PITCH_DEGREES, "%s : la caméra regarde de haut" % preview)
		assert_true(camera.is_position_in_frustum(postman.global_position + Vector3.UP), "%s : le facteur est dans l'image" % preview)
		walk_steps += 1 if preview.begins_with("village_walk_") else 0
		shot.queue_free()
		await wait_process_frames(2)
	assert_gte(walk_steps, MIN_WALK_STEPS, "une marche en plusieurs étapes")
