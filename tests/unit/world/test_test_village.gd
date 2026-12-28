extends GutTest
## P1-04 : le village de test. Le facteur marche du bureau de poste aux trois maisons, la caméra
## le suit d'un plan en plongée qui glisse sur tout le village et l'enfant ne la pilote jamais.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
## Le temps de jeu passe plus vite pendant les trajets : les tests restent courts.
const TIME_SCALE: float = 4.0
const ARRIVED: float = 0.4
const MAX_TRIP_FRAMES: int = 900
const HOUSES: Array[String] = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]

var root: Control
var world: Node3D
var postman: Postman
var camera: GuidedCamera


func before_each() -> void:
	Engine.time_scale = TIME_SCALE
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	camera = world.get_node("Camera") as GuidedCamera
	await wait_physics_frames(3)


func after_each() -> void:
	Engine.time_scale = 1.0
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)


func _door(building: String) -> Vector3:
	var node: Building = world.find_child(building, true, false) as Building
	return node.door().global_position


func _zone() -> CameraZone:
	return world.get_node("CameraZones/VillageZone") as CameraZone


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _in_frame() -> bool:
	var feet: Vector3 = postman.global_position + Vector3.UP * 0.1
	var head: Vector3 = postman.global_position + Vector3.UP * 1.5
	return camera.is_position_in_frustum(feet) and camera.is_position_in_frustum(head)


## Guide le facteur jusqu'à `goal` ; rend le nombre d'images où il est sorti du cadre, -1 s'il n'arrive pas.
func _walk_to(goal: Vector3) -> int:
	postman.controlled = false
	var out_of_frame: int = 0
	for frame: int in MAX_TRIP_FRAMES:
		var to_goal: Vector3 = _flat(goal - postman.global_position)
		if to_goal.length() < ARRIVED:
			postman.walk_direction = Vector3.ZERO
			return out_of_frame
		postman.walk_direction = to_goal.normalized() * minf(1.0, to_goal.length())
		await wait_physics_frames(1)
		if not _in_frame():
			out_of_frame += 1
	postman.walk_direction = Vector3.ZERO
	return -1


func _street_route_to(house: String) -> Array[Vector3]:
	var door: Vector3 = _flat(_door(house))
	var route: Array[Vector3] = [Vector3(0.0, 0.0, 1.0)]
	if door.z > VillageGround.SQUARE.end.y:
		route.append(Vector3(0.0, 0.0, 18.0))
	route.append(Vector3(door.x, 0.0, route[-1].z))
	route.append(door)
	return route


func _walk_along(route: Array[Vector3]) -> int:
	var out_of_frame: int = 0
	for goal: Vector3 in route:
		var out_on_this_leg: int = await _walk_to(goal)
		if out_on_this_leg == -1:
			return -1
		out_of_frame += out_on_this_leg
	return out_of_frame


func test_village_has_a_post_office_and_six_houses() -> void:
	assert_true(world.get_node("PostOffice") is Building, "un bureau de poste")
	for house: String in HOUSES:
		assert_true(world.get_node("Houses/" + house) is Building, house)
		assert_gt(_door(house).distance_to(_door("PostOffice")), 6.0, "%s est à distance de la poste" % house)
	assert_eq(world.get_node("Houses").get_child_count(), 6, "six maisons")


func test_postman_starts_at_the_post_office() -> void:
	assert_lt(_flat(postman.global_position - _door("PostOffice")).length(), 1.5)
	assert_eq(camera.zone(), _zone(), "la caméra cadre le village au départ")


func test_postman_walks_from_the_post_office_to_each_house_and_the_camera_keeps_him_framed() -> void:
	for house: String in HOUSES:
		var route: Array[Vector3] = _street_route_to(house)
		var out_there: int = await _walk_along(route)
		assert_ne(out_there, -1, "le facteur atteint la porte de %s depuis la poste" % house)
		assert_eq(out_there, 0, "vers %s : le facteur reste dans le cadre à chaque image" % house)
		await wait_physics_frames(120)
		var zone: CameraZone = _zone()
		assert_eq(camera.zone(), zone, "devant %s, la caméra suit toujours le même plan" % house)
		var shot: Transform3D = zone.framing(postman.global_position)
		assert_almost_eq(camera.global_position.distance_to(shot.origin), camera.lift(), 0.05, "plan de %s atteint, relevé si une maison cache le facteur" % house)
		if camera.lift() == 0.0:
			assert_almost_eq(camera.fov, zone.fov, 0.1, "plan de %s au champ de la zone" % house)
		else:
			assert_lt(camera.fov, zone.fov, "plan de %s relevé, champ resserré sur le facteur" % house)
		route.reverse()
		route.append(_door("PostOffice"))
		assert_eq(await _walk_along(route), 0, "retour à la poste : le facteur reste dans le cadre")


func test_framing_follows_the_postman_only_within_the_zone_bounds() -> void:
	var zone: CameraZone = _zone()
	var center: Vector3 = zone.global_position
	var near: Transform3D = zone.framing(center + Vector3(1.0, 0.0, 0.0))
	var far: Transform3D = zone.framing(center + Vector3(zone.follow_max.x + 30.0, 0.0, 0.0))
	var edge: Transform3D = zone.framing(center + Vector3(zone.follow_max.x, 0.0, 0.0))
	assert_almost_eq(near.origin.x - zone.framing(center).origin.x, 1.0, 0.001, "le plan suit le facteur")
	assert_almost_eq(far.origin.distance_to(edge.origin), 0.0, 0.001, "mais pas au-delà des bornes")


func test_stick_up_walks_into_the_screen_and_right_walks_right() -> void:
	var start: Vector3 = postman.global_position
	Input.action_press(&"move_forward")
	await wait_physics_frames(10)
	Input.action_release(&"move_forward")
	var moved: Vector3 = postman.global_position - start
	var into_screen: Vector3 = _flat(-camera.global_basis.z).normalized()
	assert_gt(moved.dot(into_screen), 0.3, "pousser vers le haut fait marcher vers le fond de l'écran")
	start = postman.global_position
	Input.action_press(&"move_right")
	await wait_physics_frames(10)
	Input.action_release(&"move_right")
	moved = postman.global_position - start
	assert_gt(moved.dot(_flat(camera.global_basis.x).normalized()), 0.3, "droite fait marcher vers la droite")


func test_no_input_steers_the_camera() -> void:
	# Aucune action pour la caméra, et le stick droit (axes 2 et 3) n'est lié à rien.
	for action: StringName in InputMap.get_actions():
		var name: String = String(action)
		assert_false(name.contains("camera") or name.contains("look"), "pas d'action caméra : %s" % name)
		for event: InputEvent in InputMap.action_get_events(action):
			var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
			if motion != null:
				assert_true(motion.axis < 2, "%s ne lit pas le stick droit" % name)
	# La caméra ne lit aucune entrée.
	for method: Dictionary in camera.get_script().get_script_method_list():
		assert_false(String(method["name"]) in ["_input", "_unhandled_input", "_unhandled_key_input", "_shortcut_input"], "GuidedCamera ne lit aucune entrée")
	# Facteur immobile : appuyer sur tous les autres boutons ne bouge pas la caméra.
	await wait_physics_frames(60)
	var before: Transform3D = camera.global_transform
	for action: StringName in InputMap.get_actions():
		if not String(action).begins_with("move_") and not String(action).begins_with("ui_"):
			Input.action_press(action)
	await wait_physics_frames(30)
	assert_true(camera.global_transform.is_equal_approx(before), "la caméra n'a pas bougé")
