extends GutTest
## #172 : la caméra guidée change de plan sans à-coup, garde le facteur dans un cadre sûr de l'écran
## et se lève quand un bâtiment le cacherait. Jouée sur le village de test.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const TIME_SCALE: float = 4.0
const ARRIVED: float = 0.4
const MAX_TRIP_FRAMES: int = 900
## Taille minimale du facteur à l'écran, en part de celle qu'il a sur la place (la perspective la fait varier un peu).
const MIN_SIZE_RATIO: float = 0.9
## Vitesses maximales tolérées de la caméra (m/s, rad/s), mesurées par pas de physique : le delta du pas est
## multiplié par le time_scale. Un vrai saut de plan (plusieurs mètres en un pas) les dépasse de très loin.
const MAX_CAMERA_SPEED: float = 9.0
const MAX_CAMERA_TURN: float = 2.4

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


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Vrai si le point est devant la caméra et dans son rectangle sûr.
func _in_safe_frame(point: Vector3) -> bool:
	if camera.is_position_behind(point):
		return false
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var screen: Vector2 = camera.unproject_position(point)
	var m: float = camera.safe_margin
	var eps: float = 1.0  # un pixel de tolérance d'arrondi
	return screen.x >= size.x * m - eps and screen.x <= size.x * (1.0 - m) + eps \
		and screen.y >= size.y * m - eps and screen.y <= size.y * (1.0 - m) + eps


func _postman_in_safe_frame() -> bool:
	var feet: Vector3 = postman.global_position + Vector3.UP * camera.feet_height
	var head: Vector3 = postman.global_position + Vector3.UP * camera.head_height
	return _in_safe_frame(feet) and _in_safe_frame(head)


## Guide le facteur jusqu'à `goal`, une image de physique à la fois ; `on_step` est appelée après chaque pas.
## Rend -1 s'il n'arrive pas, sinon 0.
func _walk_to(goal: Vector3, on_step: Callable) -> int:
	postman.controlled = false
	for frame: int in MAX_TRIP_FRAMES:
		var to_goal: Vector3 = _flat(goal - postman.global_position)
		if to_goal.length() < ARRIVED:
			postman.walk_direction = Vector3.ZERO
			return 0
		postman.walk_direction = to_goal.normalized() * minf(1.0, to_goal.length())
		await wait_physics_frames(1)
		on_step.call()
	postman.walk_direction = Vector3.ZERO
	return -1


func _village_zone() -> CameraZone:
	return world.get_node("CameraZones/VillageZone") as CameraZone


## Une grande tournée du village, de la poste à l'étang puis à la rive, en passant par les rues : le plan unique
## suit le facteur de bout en bout.
const TOUR: Array[Vector3] = [
	Vector3(0.0, 0.0, -5.0), Vector3(-9.0, 0.0, -1.5), Vector3(-26.0, 0.0, 1.0), Vector3(-9.0, 0.0, 1.0),
	Vector3(0.0, 0.0, 5.0), Vector3(0.0, 0.0, 13.0), Vector3(10.0, 0.0, 13.0), Vector3(0.0, 0.0, 13.0),
	Vector3(0.0, 0.0, 19.0), Vector3(0.0, 0.0, 5.0), Vector3(10.0, 0.0, 1.0), Vector3(38.0, 0.0, 0.0),
]


func test_the_postman_stays_in_the_safe_frame_all_around_the_village() -> void:
	var outside: Array[String] = []
	var check: Callable = func() -> void:
		if not _postman_in_safe_frame():
			outside.append("%s @ %s" % [camera.zone().name if camera.zone() != null else "?", postman.global_position])
	assert_true(_postman_in_safe_frame(), "au départ")
	for goal: Vector3 in TOUR:
		assert_eq(await _walk_to(goal, check), 0, "le facteur atteint %s" % goal)
		assert_eq(camera.zone(), _village_zone(), "la caméra a son plan en %s" % goal)
	assert_eq(outside, [] as Array[String], "le facteur n'a jamais quitté le cadre sûr à un pas de physique")


func _postman_height_on_screen() -> float:
	var feet: Vector2 = camera.unproject_position(postman.global_position)
	var head: Vector2 = camera.unproject_position(postman.global_position + Vector3.UP * camera.head_height)
	return feet.distance_to(head)


func _on_screen(point: Vector3) -> bool:
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var screen: Vector2 = camera.unproject_position(point)
	return not camera.is_position_behind(point) and Rect2(Vector2.ZERO, size).has_point(screen)


func _guide_tip_on_screen(heading: Vector3) -> bool:
	return _on_screen(postman.global_position + heading * (RoundScene.GUIDE_AHEAD + RoundScene.GUIDE_HEAD_LENGTH))


## Un bâtiment plein posé dans le village (couche des bâtiments qui cachent le facteur), connu du serveur de physique.
func _building(size: Vector3, center: Vector3) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	autofree(wall)
	wall.global_position = center
	# Le serveur de physique ne connaît le mur qu'au pas suivant : on se place juste après, sans laisser la caméra monter.
	Engine.time_scale = 1.0
	await wait_physics_frames(2)
	Engine.time_scale = TIME_SCALE
	return wall


func _inside(wall: StaticBody3D, point: Vector3) -> bool:
	var size: Vector3 = ((wall.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
	return AABB(wall.global_position - size * 0.5, size).has_point(point)


func test_the_postman_stays_as_big_on_screen_behind_a_house_as_on_the_square() -> void:
	await wait_physics_frames(60)
	var on_the_square: float = _postman_height_on_screen()
	var on_the_square_fov: float = camera.fov
	var headings: Array[Vector3] = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
	var seen_on_the_square: Array[Vector3] = headings.filter(_guide_tip_on_screen)
	assert_gt(seen_on_the_square.size(), 1, "sur la place, la flèche jaune se voit dans la plupart des sens")
	# Une maison de rue (4,4 m de haut, comme celles du village) dont la façade est à 1,5 m du facteur, côté caméra.
	var house: StaticBody3D = await _building(Vector3(8.0, 4.4, 3.0), postman.global_position + Vector3(0.0, 2.2, 3.0))
	assert_true(_blocked(), "la maison cache le facteur")
	await wait_physics_frames(240)
	assert_gt(camera.lift(), 0.0, "la caméra s'est levée")
	assert_false(_inside(house, camera.global_position), "la caméra passe au-dessus de la maison, jamais dedans")
	assert_false(_blocked(), "le facteur se voit par-dessus le toit")
	assert_lt(camera.fov, on_the_square_fov, "levée, la caméra resserre son champ")
	assert_gte(_postman_height_on_screen(), on_the_square * MIN_SIZE_RATIO, "le facteur garde la taille de la place (%.0f px)" % on_the_square)
	for heading: Vector3 in seen_on_the_square:
		assert_true(_guide_tip_on_screen(heading), "la flèche jaune vers %s reste à l'écran" % heading)


func test_the_safe_frame_corrects_a_shot_that_would_let_the_postman_leave() -> void:
	# Plan serré et figé (fov 25, la zone ne suit pas) : le facteur sort du cadre sûr du plan, la caméra se décale.
	var zone: CameraZone = _village_zone()
	zone.follow_strength = 0.0
	zone.fov = 25.0
	var outside: Array[int] = []
	var check: Callable = func() -> void:
		if not _postman_in_safe_frame():
			outside.append(1)
	await _walk_to(Vector3(zone.global_position.x, 0.0, zone.global_position.z), check)
	await wait_physics_frames(150)
	var settled: Vector3 = camera.global_position
	outside.clear()
	await _walk_to(Vector3(zone.global_position.x + 3.5, 0.0, zone.global_position.z), check)
	assert_eq(camera.zone(), zone, "il est resté dans la zone")
	assert_eq(outside.size(), 0, "le plan ne suit pas, la caméra se décale pour garder le facteur dans le cadre")
	assert_gt(camera.global_position.distance_to(settled), 0.02, "la caméra s'est bien décalée")


func _step_size(before: Transform3D, after: Transform3D) -> Dictionary:
	var angle: float = before.basis.get_rotation_quaternion().angle_to(after.basis.get_rotation_quaternion())
	return {"move": before.origin.distance_to(after.origin), "turn": angle}


func test_walking_back_and_forth_never_makes_the_camera_jump() -> void:
	var border: float = 0.0
	var z: float = 4.0
	await _walk_to(Vector3(border - 1.2, 0.0, z), func() -> void: pass)
	await wait_physics_frames(60)
	# L'état passe par un dictionnaire : une lambda GDScript copie les nombres qu'elle capture.
	var state: Dictionary = {"move": 0.0, "turn": 0.0, "last": camera.global_transform, "zones": {}}
	var record: Callable = func() -> void:
		var step: Dictionary = _step_size(state["last"], camera.global_transform)
		state["move"] = maxf(state["move"], step["move"])
		state["turn"] = maxf(state["turn"], step["turn"])
		state["last"] = camera.global_transform
		if camera.zone() != null:
			state["zones"][camera.zone().name] = true
	for pass_index: int in 4:
		await _walk_to(Vector3(border + 1.2, 0.0, z), record)
		await _walk_to(Vector3(border - 1.2, 0.0, z), record)
	assert_eq(state["zones"].size(), 1, "un seul plan suit le facteur dans les deux sens")
	var step_time: float = Engine.time_scale / float(Engine.physics_ticks_per_second)
	assert_lt(state["move"], MAX_CAMERA_SPEED * step_time, "la caméra ne saute pas (déplacement par pas)")
	assert_lt(state["turn"], MAX_CAMERA_TURN * step_time, "la caméra ne saute pas (rotation par pas)")


func test_a_building_between_camera_and_postman_lifts_the_camera_until_he_is_visible() -> void:
	await wait_physics_frames(60)
	var head: Vector3 = postman.global_position + Vector3.UP * camera.head_height
	var wall: StaticBody3D = await _building(Vector3(3.0, 3.0, 0.5), camera.global_position.lerp(head, 0.5))
	assert_true(_blocked(), "le mur cache le facteur")
	await wait_physics_frames(120)
	assert_gt(camera.lift(), 0.0, "la caméra s'est levée")
	assert_false(_blocked(), "le facteur est de nouveau visible")
	assert_true(_postman_in_safe_frame(), "et toujours dans le cadre")
	wall.queue_free()
	await wait_physics_frames(240)
	assert_almost_eq(camera.lift(), 0.0, 0.01, "la voie libre, la caméra redescend")


func _blocked() -> bool:
	var head: Vector3 = postman.global_position + Vector3.UP * camera.head_height
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(camera.global_position, head, camera.occluder_mask)
	query.exclude = [postman.get_rid()]
	return not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func test_leaving_a_delivery_set_glides_from_the_set_without_jumping() -> void:
	await wait_physics_frames(60)
	var set_shot: Transform3D = Transform3D(Basis.looking_at(Vector3(0.3, -0.5, -1.0), Vector3.UP), camera.global_position + Vector3(14.0, 3.0, 9.0))
	camera.enter_set(set_shot, 30.0)
	await wait_physics_frames(200)
	assert_true(camera.in_set())
	assert_lt(camera.global_position.distance_to(set_shot.origin), 0.5, "la caméra est posée dans le décor")
	camera.leave_set()
	assert_false(camera.in_set())
	# Pas de physique joués à la main, un par un : indépendant de la cadence et du time_scale du moteur.
	camera.set_physics_process(false)
	var step_time: float = 1.0 / 60.0
	var last: Vector3 = camera.global_position
	var worst: float = 0.0
	for i: int in 20:
		camera._physics_process(step_time)
		worst = maxf(worst, last.distance_to(camera.global_position))
		last = camera.global_position
	camera.set_physics_process(true)
	assert_lt(worst, camera.max_speed * step_time + 0.05, "elle glisse depuis le décor, sans sauter vers l'ancien plan")


func test_the_camera_ends_its_rejoin_even_while_the_postman_keeps_walking() -> void:
	await wait_physics_frames(60)
	var set_shot: Transform3D = Transform3D(Basis.looking_at(Vector3(0.3, -0.5, -1.0), Vector3.UP), camera.global_position + Vector3(14.0, 3.0, 9.0))
	camera.enter_set(set_shot, 30.0)
	await wait_physics_frames(200)
	camera.leave_set()
	assert_true(camera.rejoining(), "la caméra rejoint son plan")
	Engine.time_scale = 1.0
	postman.controlled = false
	postman.walk_direction = Vector3(1.0, 0.0, 0.0)
	var frames: int = 0
	while camera.rejoining() and frames < 400:
		await wait_physics_frames(1)
		frames += 1
	postman.walk_direction = Vector3.ZERO
	assert_false(camera.rejoining(), "le rejoint finit en quelques secondes, le facteur marchant encore")


func test_coming_back_from_a_set_far_behind_the_horizon_ends_on_the_village_with_the_postman_in_frame() -> void:
	await wait_physics_frames(60)
	var far_shot: Transform3D = Transform3D(Basis.looking_at(Vector3(0.0, -0.2, -1.0), Vector3.UP), PlaceSets.ORIGIN + Vector3(0.0, 2.0, 8.0))
	camera.enter_set(far_shot, 30.0)
	await wait_physics_frames(300)
	camera.leave_set()
	var frames: int = 0
	while camera.rejoining() and frames < 600:
		await wait_physics_frames(1)
		frames += 1
	assert_false(camera.rejoining(), "le retour finit")
	var plan: Transform3D = camera.zone().framing(postman.global_position)
	assert_lt(camera.global_position.distance_to(plan.origin), 3.0, "la caméra est revenue au plan de la zone, pas restée sur la route du décor")
	assert_true(_postman_in_safe_frame(), "le facteur est dans le cadre sûr dès que le retour finit")


func test_leaving_a_far_set_cuts_to_the_village_so_the_first_frame_shows_the_postman() -> void:
	await wait_physics_frames(60)
	var far_shot: Transform3D = Transform3D(Basis.looking_at(Vector3(0.0, -0.2, -1.0), Vector3.UP), PlaceSets.ORIGIN + Vector3(0.0, 2.0, 8.0))
	camera.enter_set(far_shot, 30.0)
	await wait_physics_frames(300)
	camera.leave_set()
	assert_false(camera.rejoining(), "pas de glissement à travers le vide")
	assert_true(_postman_in_safe_frame(), "dès l'instant de la sortie, le facteur est dans le cadre")
	await wait_physics_frames(1)
	assert_true(_postman_in_safe_frame(), "et à la première image de la marche")
	assert_lt(camera.global_position.distance_to(camera.zone().framing(postman.global_position).origin), 3.0)


func test_following_inside_a_shot_can_be_gentle() -> void:
	var zone: CameraZone = _village_zone()
	var center: Vector3 = zone.global_position
	var full: float = zone.framing(center + Vector3(1.0, 0.0, 0.0)).origin.x - zone.framing(center).origin.x
	zone.follow_strength = 0.4
	var gentle: float = zone.framing(center + Vector3(1.0, 0.0, 0.0)).origin.x - zone.framing(center).origin.x
	assert_almost_eq(full, 1.0, 0.001)
	assert_almost_eq(gentle, 0.4, 0.001, "le plan ne suit que 40 % du mouvement")
