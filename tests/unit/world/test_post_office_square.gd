extends GutTest
## #169 : la place du bureau de poste en volume. Rues qui sortent de la place, horizon, maisons avec
## leur profondeur, et de 3 à 5 plans cadrés (`CameraZone`) qui les montrent tous. Les contrats de
## l'ancien village tiennent : bâtiments livrables avec leur `Door`, facteur arrêté par les maisons et
## par les bords, aucun texte dans la scène 3D.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const SQUARE: String = "res://scenes/world/post_office_square.tscn"
## Une rue compte comme vue quand son embouchure est dans le cadre de la caméra.
const MIN_STREETS_PER_SHOT: int = 2
## Marge entre l'axe d'une rue (largeur 3) et le mur d'une façade.
const STREET_MARGIN: float = 1.4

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


func _zones() -> Array[CameraZone]:
	var out: Array[CameraZone] = []
	for child: Node in world.get_node("CameraZones").get_children():
		out.append(child as CameraZone)
	return out


## La demi-largeur de la façade d'un bâtiment (#225 : celle de la maison du kit, en cellules).
func _half_width(building: Building) -> float:
	return (building as KitHouse).width * 0.5 * building.scale.x


## Pose le facteur au centre de la zone et laisse le plan se poser.
func _stand_in(zone: CameraZone) -> void:
	postman.controlled = false
	postman.walk_direction = Vector3.ZERO
	postman.global_position = zone.global_position
	await wait_physics_frames(90)


func test_the_old_village_scene_is_gone() -> void:
	assert_false(ResourceLoader.exists("res://scenes/world/test_village_world.tscn"), "la place remplace l'ancien monde")
	assert_true(ResourceLoader.exists(SQUARE))


func test_deliverable_buildings_keep_their_door() -> void:
	var buildings: Array[Node] = world.find_children("*", "Building", true, false)
	assert_eq(buildings.size(), 4, "la poste et trois maisons à livrer")
	for building: Node in buildings:
		assert_not_null((building as Building).door(), "%s a sa porte" % building.name)
	assert_true(world.get_node("PostOffice") is Building)


func test_scenery_volumes_are_not_deliverable_buildings() -> void:
	assert_eq(scenery.find_children("*", "Building", true, false).size(), 0, "le décor n'est pas sur la carte")


func test_streets_leave_the_square_and_turn_out_of_sight() -> void:
	assert_gte(scenery.streets.size(), MIN_STREETS_PER_SHOT, "au moins deux rues")
	assert_eq(scenery.mouths.size(), scenery.streets.size(), "une embouchure par rue")
	var turns: Dictionary = {}
	for street: Node3D in scenery.streets:
		var straight: MeshInstance3D = street.get_node("Straight") as MeshInstance3D
		var bend: MeshInstance3D = street.get_node("Bend") as MeshInstance3D
		assert_gt((straight.mesh as BoxMesh).size.z, 8.0, "%s s'enfonce derrière les maisons" % street.name)
		assert_gt(absf(bend.rotation.y), 0.3, "%s tourne" % street.name)
		turns[signf(bend.rotation.y)] = true
		assert_lt(straight.global_position.z, 0.0, "%s est derrière la rangée de façades" % street.name)
	assert_eq(turns.size(), 2, "les rues ne tournent pas toutes du même côté")


func test_every_street_mouth_is_between_two_facades() -> void:
	var fronts: Array[Building] = []
	for node: Node in world.find_children("*", "Building", true, false):
		fronts.append(node as Building)
	for mouth: Marker3D in scenery.mouths:
		for building: Building in fronts:
			var half: float = _half_width(building) + STREET_MARGIN
			assert_gt(absf(mouth.global_position.x - building.global_position.x), half, "%s ne passe pas à travers %s" % [mouth.get_parent().name, building.name])


func test_there_is_a_horizon_of_hills_and_rooftops() -> void:
	assert_gte(scenery.hills.size(), 3, "des collines au fond")
	assert_gte(scenery.backdrop_houses.size(), 10, "des toits au loin")
	var sea: float = world.get_node("Ground").global_position.z
	for hill: MeshInstance3D in scenery.hills:
		assert_lt(hill.global_position.z, sea, "les collines sont loin derrière la place")


func test_between_three_and_five_framed_shots() -> void:
	var count: int = _zones().size()
	assert_gte(count, 3)
	assert_lte(count, 5)
	assert_eq(camera.zone(), world.get_node("CameraZones/PostOfficeZone"), "l'arrivée est le plan de la poste")


func test_every_shot_shows_depth_streets_and_horizon() -> void:
	for zone: CameraZone in _zones():
		await _stand_in(zone)
		assert_eq(camera.zone(), zone, "%s : le plan est pris" % zone.name)
		var streets: int = 0
		for mouth: Marker3D in scenery.mouths:
			if camera.is_position_in_frustum(mouth.global_position):
				streets += 1
		assert_gte(streets, MIN_STREETS_PER_SHOT, "%s : au moins deux rues qui sortent de la place" % zone.name)
		var hills: int = 0
		for hill: MeshInstance3D in scenery.hills:
			var summit: Vector3 = hill.global_position + Vector3.UP * hill.scale.y
			if camera.is_position_in_frustum(summit):
				hills += 1
		assert_gte(hills, 1, "%s : un horizon de collines" % zone.name)
		var with_depth: int = 0
		for node: Node in world.find_children("*", "Building", true, false):
			var building: Building = node as Building
			var side: float = absf(camera.global_position.x - building.global_position.x)
			if camera.is_position_in_frustum(building.global_position + Vector3.UP * 2.0) and side > _half_width(building) + 0.3:
				with_depth += 1
		assert_gte(with_depth, 1, "%s : un bâtiment vu de biais, avec son mur de côté" % zone.name)
		assert_gt(camera.global_position.y, 2.0, "%s : la caméra voit les toits d'en haut" % zone.name)


func test_the_postman_is_stopped_by_houses_and_edges() -> void:
	postman.controlled = false
	postman.global_position = Vector3(-4.0, 0.0, 2.0)
	postman.walk_direction = Vector3(0.0, 0.0, -1.0)
	await wait_physics_frames(90)
	assert_gt(postman.global_position.z, -0.6, "la façade d'une maison l'arrête")
	postman.global_position = Vector3(-5.0, 0.0, 6.0)
	postman.walk_direction = Vector3(0.0, 0.0, 1.0)
	await wait_physics_frames(90)
	assert_lt(postman.global_position.z, 7.1, "le bord sud de la place l'arrête")
	postman.global_position = Vector3(-16.0, 0.0, 2.0)
	postman.walk_direction = Vector3(-1.0, 0.0, 0.0)
	await wait_physics_frames(90)
	assert_gt(postman.global_position.x, -18.1, "le bord ouest l'arrête")


func test_the_fountain_stops_the_postman_but_leaves_the_door_line_free() -> void:
	var door_line: float = (world.get_node("Houses/HouseA") as Building).door().global_position.z
	assert_gt(scenery.fountain.global_position.z - SquareScenery.FOUNTAIN_RADIUS, door_line + 1.0, "la fontaine ne barre pas la ligne des portes")
	postman.controlled = false
	postman.global_position = Vector3(0.0, 0.0, 6.5)
	postman.walk_direction = Vector3(0.0, 0.0, -1.0)
	await wait_physics_frames(120)
	assert_gt(postman.global_position.z, scenery.fountain.global_position.z + 0.7, "il contourne la fontaine, il ne la traverse pas")


func test_post_office_spots_still_sit_around_the_post_office() -> void:
	for id: String in PostOfficeDecor.SPOTS:
		var spot: Vector3 = PostOfficeDecor.SPOTS[id]
		var world_spot: Vector3 = (world.get_node("PostOffice") as Node3D).to_global(spot)
		assert_lt(Vector2(world_spot.x, world_spot.z).distance_to(Vector2(-13.0, 0.0)), 6.0, "%s reste autour de la poste" % id)
		for hill: MeshInstance3D in scenery.hills:
			assert_gt(hill.global_position.distance_to(world_spot), 20.0)


func test_no_label3d_in_the_square() -> void:
	assert_eq(world.find_children("*", "Label3D", true, false).size(), 0, "les mots restent hors du monde 3D")
