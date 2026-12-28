extends GutTest
## #169, #347 : le village est une maquette vue d'en haut, en profondeur : une place au centre avec le bureau de
## poste, des rues dans plusieurs directions, la rivière, l'étang et les champs sur les bords, un seul plan de
## caméra qui regarde de 45 à 55° au-dessus du facteur et le suit. Les contrats du village tiennent : bâtiments
## livrables avec leur `Door`, facteur arrêté par les maisons et par les bords, aucun texte dans la scène 3D.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const SQUARE: String = "res://scenes/world/post_office_square.tscn"
const MIN_STREETS: int = 4
const MIN_DIRECTIONS: int = 4
const MIN_PITCH_DEGREES: float = 45.0
const MAX_PITCH_DEGREES: float = 55.0
const FRAMING_SPOTS: Array[Vector3] = [
	Vector3(0.0, 0.0, -6.0), Vector3(-17.0, 0.0, 1.0), Vector3(12.0, 0.0, 1.0), Vector3(38.0, 0.0, 0.0),
	Vector3(31.0, 0.0, 1.0), Vector3(0.0, 0.0, 14.0), Vector3(0.0, 0.0, 20.0), Vector3(-22.5, 0.0, -12.0),
]
const MIN_POSTMAN_SCREEN_SHARE: float = 1.0 / 8.0
const POSTMAN_HEIGHT: float = 1.8
const VISIBLE_GROUND_AROUND_POSTMAN: float = 2.0
const MAX_VISIBLE_STREET_LENGTH: float = 14.0
const STREET_SAMPLE_STEP: float = 1.0
## Le temps que la caméra, qui glisse à vitesse bornée, rejoigne un facteur posé à l'autre bout du village.
const SETTLE_FRAMES: int = 300

var root: Control
var world: Node3D
var postman: Postman
var camera: GuidedCamera
var scenery: SquareScenery


func before_each() -> void:
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	camera = world.get_node("Camera") as GuidedCamera
	scenery = world.get_node("Scenery") as SquareScenery
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)


func _stand_at(spot: Vector3) -> void:
	postman.controlled = false
	postman.walk_direction = Vector3.ZERO
	postman.global_position = spot
	await wait_physics_frames(SETTLE_FRAMES)


func _footprint(building: Building) -> Rect2:
	var shape: CollisionShape3D = building.get_node("Shape") as CollisionShape3D
	var size: Vector3 = (shape.shape as BoxShape3D).size
	var box: AABB = shape.global_transform * AABB(-size * 0.5, size)
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


func _street_points(street: Node3D) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var mouth: Vector3 = (street.get_node("Mouth") as Node3D).global_position
	var far: Vector3 = street.global_position * 2.0 - mouth
	var length: float = mouth.distance_to(far)
	var step: int = 0
	while float(step) * STREET_SAMPLE_STEP <= length:
		points.append(mouth.lerp(far, float(step) * STREET_SAMPLE_STEP / length))
		step += 1
	return points


func test_the_old_village_scene_is_gone() -> void:
	assert_false(ResourceLoader.exists("res://scenes/world/test_village_world.tscn"), "la place remplace l'ancien monde")
	assert_true(ResourceLoader.exists(SQUARE))


func test_deliverable_buildings_keep_their_door() -> void:
	var buildings: Array[Node] = world.find_children("*", "Building", true, false)
	assert_eq(buildings.size(), 7, "la poste et six maisons à livrer")
	for building: Node in buildings:
		assert_not_null((building as Building).door(), "%s a sa porte" % building.name)
	assert_true(world.get_node("PostOffice") is Building)


func test_scenery_volumes_are_not_deliverable_buildings() -> void:
	assert_eq(scenery.find_children("*", "Building", true, false).size(), 0, "le décor n'est pas sur la carte")


func test_the_village_is_laid_out_in_depth_around_a_central_square() -> void:
	var xs: Array[float] = []
	var zs: Array[float] = []
	for node: Node in world.find_children("*", "Building", true, false):
		var at: Vector3 = (node as Building).global_position
		xs.append(at.x)
		zs.append(at.z)
	assert_gt(zs.max() - zs.min(), 12.0, "les maisons s'étalent en profondeur, pas sur une seule ligne")
	assert_gt(xs.max() - xs.min(), 30.0, "le village s'étend aussi en largeur")
	var post_office: Vector3 = (world.get_node("PostOffice") as Node3D).global_position
	var around: int = 0
	for node: Node in world.get_node("Houses").get_children():
		var offset: Vector3 = (node as Node3D).global_position - post_office
		if absf(offset.z) > 2.0:
			around += 1
	assert_gte(around, 4, "des maisons devant ou derrière le bureau de poste, pas seulement à côté")
	assert_lt(scenery.fountain.global_position.distance_to(Vector3.ZERO), 1.0, "la fontaine est au centre de la place")


func test_streets_leave_the_square_in_several_directions() -> void:
	assert_gte(scenery.streets.size(), MIN_STREETS, "des rues et des sentiers")
	assert_eq(scenery.mouths.size(), scenery.streets.size(), "une embouchure par rue")
	var directions: Dictionary = {}
	for street: Node3D in scenery.streets:
		assert_gt(street.get_child_count(), 8 * 4, "%s est une vraie rue (plus de 8 rangées de dalles)" % street.name)
		var way: Vector3 = (street.global_position - (street.get_node("Mouth") as Node3D).global_position).normalized()
		directions[Vector2i(roundi(way.x), roundi(way.z))] = true
	assert_gte(directions.size(), MIN_DIRECTIONS, "les rues partent dans au moins %d directions" % MIN_DIRECTIONS)


func test_no_street_runs_through_a_deliverable_building() -> void:
	for street: Node3D in scenery.streets:
		for point: Vector3 in _street_points(street):
			for node: Node in world.find_children("*", "Building", true, false):
				var footprint: Rect2 = _footprint(node as Building).grow(SquareScenery.STREET_WIDTH * 0.5)
				assert_false(footprint.has_point(Vector2(point.x, point.z)), "%s ne traverse pas %s en %s" % [street.name, node.name, point])


func test_the_houses_along_the_streets_are_solid_and_leave_the_streets_free() -> void:
	var houses: Array[Node] = scenery.get_node("Streets/RoadsideHouses").get_children()
	assert_gte(houses.size(), 8, "des maisons au bord des rues et de la place")
	for house: Node in houses:
		var shape: CollisionShape3D = house.get_node_or_null("Body/Shape") as CollisionShape3D
		assert_not_null(shape, "%s : le facteur la contourne" % house.name)
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var box: AABB = shape.global_transform * AABB(-size * 0.5, size)
		var footprint: Rect2 = Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(SquareScenery.STREET_WIDTH * 0.5)
		for street: Node3D in scenery.streets:
			for point: Vector3 in _street_points(street):
				assert_false(footprint.has_point(Vector2(point.x, point.z)), "%s ne barre pas %s en %s" % [house.name, street.name, point])


func test_there_is_a_horizon_of_hills_and_rooftops() -> void:
	assert_gte(scenery.hills.size(), 3, "des collines au fond")
	assert_gte(scenery.backdrop_houses.size(), 10, "des toits au loin")
	var sea: float = world.get_node("Ground").global_position.z
	for hill: MeshInstance3D in scenery.hills:
		assert_lt(hill.global_position.z, sea, "les collines sont loin derrière la place")


func test_one_zone_covers_the_whole_village_and_looks_from_above_at_about_fifty_degrees() -> void:
	var zones: Array[Node] = world.get_node("CameraZones").get_children()
	assert_eq(zones.size(), 1, "un seul plan, qui suit le facteur partout")
	var zone: CameraZone = zones[0] as CameraZone
	var pitch: float = rad_to_deg(atan2(zone.view_offset.y - zone.look_height, zone.view_offset.z))
	assert_between(pitch, MIN_PITCH_DEGREES, MAX_PITCH_DEGREES, "la caméra regarde d'un peu au-dessus")
	var shape: BoxShape3D = (zone.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
	for building: Node in world.find_children("*", "Building", true, false):
		var offset: Vector3 = (building as Building).global_position - zone.global_position
		assert_lt(absf(offset.x), shape.size.x * 0.5, "%s est dans la zone" % building.name)
		assert_lt(absf(offset.z), shape.size.z * 0.5, "%s est dans la zone" % building.name)
	assert_eq(zone.follow_strength, 1.0, "le plan suit le facteur pas à pas")


func test_the_camera_follows_the_postman_around_the_village_and_sees_all_around_him() -> void:
	for spot: Vector3 in FRAMING_SPOTS:
		await _stand_at(spot)
		assert_eq(camera.zone(), world.get_node("CameraZones/VillageZone"), "%s : le plan est pris" % spot)
		var pitch: float = rad_to_deg(-camera.global_basis.get_euler().x)
		assert_between(pitch, MIN_PITCH_DEGREES, MAX_PITCH_DEGREES, "%s : la caméra regarde de haut" % spot)
		for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			assert_true(camera.is_position_in_frustum(spot + way * VISIBLE_GROUND_AROUND_POSTMAN), "%s : le sol à %s m (%s) est dans l'image" % [spot, VISIBLE_GROUND_AROUND_POSTMAN, way])
		var screen_height: float = camera.get_viewport().get_visible_rect().size.y
		var feet: Vector2 = camera.unproject_position(spot)
		var head: Vector2 = camera.unproject_position(spot + Vector3.UP * POSTMAN_HEIGHT)
		assert_gte((feet.y - head.y) / screen_height, MIN_POSTMAN_SCREEN_SHARE, "%s : le facteur fait au moins 1/8 de la hauteur de l'écran, visage, casquette et sac lisibles" % spot)
		assert_between(head.y, 0.0, screen_height, "%s : la tête du facteur est dans l'image" % spot)
		assert_between(feet.y, 0.0, screen_height, "%s : ses pieds sont dans l'image" % spot)
		var ground_seen: float = camera.global_position.distance_to(spot) * 2.0 * tan(deg_to_rad(camera.fov) * 0.5)
		assert_lt(ground_seen, MAX_VISIBLE_STREET_LENGTH, "%s : l'écran montre une rue ou un coin de place, pas tout le village" % spot)
		assert_lt(camera.global_position.distance_to(spot + Vector3.UP), 16.0, "%s : la caméra reste près du facteur" % spot)


func test_the_postman_is_stopped_by_houses_and_edges() -> void:
	postman.controlled = false
	var house_a: Building = world.get_node("Houses/HouseA") as Building
	var front: Rect2 = _footprint(house_a)
	postman.global_position = Vector3(house_a.global_position.x, 0.0, front.end.y + 2.0)
	postman.walk_direction = Vector3(0.0, 0.0, -1.0)
	await wait_physics_frames(90)
	assert_gt(postman.global_position.z, front.end.y - 0.2, "la façade d'une maison l'arrête")
	postman.global_position = Vector3(-5.0, 0.0, 26.0)
	postman.walk_direction = Vector3(0.0, 0.0, 1.0)
	await wait_physics_frames(120)
	assert_lt(postman.global_position.z, 30.1, "le bord sud du village l'arrête")
	postman.global_position = Vector3(-33.0, 0.0, 1.0)
	postman.walk_direction = Vector3(-1.0, 0.0, 0.0)
	await wait_physics_frames(90)
	assert_gt(postman.global_position.x, -37.2, "le bord ouest l'arrête")


func test_the_fountain_stops_the_postman_but_leaves_the_post_office_door_free() -> void:
	var door: Vector3 = (world.get_node("PostOffice") as Building).door().global_position
	assert_lt(door.z, scenery.fountain.global_position.z - 4.0, "la porte du bureau de poste est au nord de la place")
	postman.controlled = false
	postman.global_position = Vector3(0.0, 0.0, -4.0)
	postman.walk_direction = Vector3(0.0, 0.0, 1.0)
	await wait_physics_frames(120)
	assert_lt(postman.global_position.z, scenery.fountain.global_position.z - SquareScenery.FOUNTAIN_RADIUS + 0.3, "la fontaine l'arrête, il ne la traverse pas")


func test_post_office_spots_still_sit_around_the_post_office() -> void:
	var office: Vector3 = (world.get_node("PostOffice") as Node3D).global_position
	for id: String in PostOfficeDecor.SPOTS:
		var spot: Vector3 = PostOfficeDecor.SPOTS[id]
		var world_spot: Vector3 = (world.get_node("PostOffice") as Node3D).to_global(spot)
		assert_lt(Vector2(world_spot.x, world_spot.z).distance_to(Vector2(office.x, office.z)), 6.0, "%s reste autour de la poste" % id)
		for hill: MeshInstance3D in scenery.hills:
			assert_gt(hill.global_position.distance_to(world_spot), 20.0)


func test_no_label3d_in_the_square() -> void:
	assert_eq(world.find_children("*", "Label3D", true, false).size(), 0, "les mots restent hors du monde 3D")
