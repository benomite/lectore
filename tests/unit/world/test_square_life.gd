extends GutTest
## #173 : la vie sur la place, première partie. Un habitant qui suit un chemin sans jamais gêner le
## facteur, et des oiseaux qui s'envolent quand le facteur approche. La scène d'aperçu les montre
## sans que personne touche aux commandes.

const PREVIEW: PackedScene = preload("res://scenes/world/life/life_preview.tscn")
const STEP: float = 1.0 / 30.0


func _path_root(points: Array, closed: bool = false) -> Node3D:
	var root: Node3D = autofree(Node3D.new())
	var path: Path3D = Path3D.new()
	path.name = "Path"
	var curve: Curve3D = Curve3D.new()
	for point: Vector3 in points:
		curve.add_point(point)
	if closed:
		curve.add_point(points[0])
	path.curve = curve
	root.add_child(path)
	add_child(root)
	return root


func _villager(root: Node3D, mode: Villager.EndMode = Villager.EndMode.LOOP) -> Villager:
	var villager: Villager = Villager.new()
	villager.path_node = NodePath("../Path")
	villager.speed = 2.0
	villager.end_mode = mode
	villager.auto_step = false
	root.add_child(villager)
	return villager


func _flock(root: Node3D, postman: Node3D = null) -> BirdFlock:
	var flock: BirdFlock = BirdFlock.new()
	flock.count = 2
	flock.scare_distance = 3.0
	flock.rest_seconds = 100.0
	flock.auto_step = false
	var perches: Node3D = Node3D.new()
	perches.name = "Perches"
	flock.add_child(perches)
	for spot: Vector3 in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(30, 0, 0), Vector3(-30, 0, 0)]:
		var marker: Node3D = Node3D.new()
		marker.position = spot
		perches.add_child(marker)
	root.add_child(flock)
	if postman != null:
		flock.set_postman(postman)
	return flock


func _run(flock: BirdFlock, seconds: float) -> void:
	for _i: int in int(seconds / STEP):
		flock.step(STEP)


# --- Critère : les oiseaux s'envolent quand le facteur approche -----------------------------------


func test_birds_arrive_flying_then_land() -> void:
	var root: Node3D = autofree(Node3D.new())
	add_child(root)
	var flock: BirdFlock = _flock(root)
	assert_eq(flock.birds.size(), 2)
	for bird: Bird in flock.birds:
		assert_eq(bird.state, Bird.State.FLYING, "ils arrivent en volant")
	_run(flock, 8.0)
	for bird: Bird in flock.birds:
		assert_eq(bird.state, Bird.State.LANDED, "ils se posent")
		assert_true(bird.perch >= 0)


func test_birds_take_off_when_the_postman_comes_within_the_distance() -> void:
	var root: Node3D = autofree(Node3D.new())
	add_child(root)
	var postman: Node3D = Node3D.new()
	root.add_child(postman)
	postman.global_position = Vector3(0.0, 0.0, 20.0)
	var flock: BirdFlock = _flock(root, postman)
	_run(flock, 8.0)
	var perch_before: Array = flock.birds.map(func(b: Bird) -> int: return b.perch)
	# Juste au-delà de la distance : ils restent posés.
	postman.global_position = Vector3(0.0, 0.0, 3.2)
	_run(flock, 1.0)
	for bird: Bird in flock.birds:
		assert_eq(bird.state, Bird.State.LANDED, "à 3,2 m (> 3 m) ils ne bougent pas")
	# Juste en deçà : ils s'envolent.
	postman.global_position = Vector3(0.0, 0.0, 2.8)
	flock.step(STEP)
	for bird: Bird in flock.birds:
		assert_eq(bird.state, Bird.State.FLYING, "à 2,8 m (< 3 m) ils s'envolent")
	# Ils se reposent ailleurs, hors de portée du facteur.
	_run(flock, 12.0)
	for i: int in flock.birds.size():
		var bird: Bird = flock.birds[i]
		assert_eq(bird.state, Bird.State.LANDED)
		assert_ne(bird.perch, perch_before[i], "ils changent de perchoir")
		assert_false(flock.is_scary(postman.global_position, bird.global_position), "loin du facteur")


func test_a_bird_that_takes_off_says_so() -> void:
	var root: Node3D = autofree(Node3D.new())
	add_child(root)
	var postman: Node3D = Node3D.new()
	root.add_child(postman)
	postman.global_position = Vector3(0.0, 0.0, 20.0)
	var flock: BirdFlock = _flock(root, postman)
	_run(flock, 8.0)
	watch_signals(flock.birds[0])
	postman.global_position = Vector3(0.0, 0.0, 1.0)
	flock.step(STEP)
	assert_signal_emitted(flock.birds[0], "took_off")


func test_with_no_free_perch_out_of_reach_they_fly_away_into_the_sky() -> void:
	var root: Node3D = autofree(Node3D.new())
	add_child(root)
	var postman: Node3D = Node3D.new()
	root.add_child(postman)
	postman.global_position = Vector3(0.0, 0.0, 20.0)
	var flock: BirdFlock = _flock(root, postman)
	flock.perches = [Vector3(0, 0, 0), Vector3(1, 0, 0)]
	_run(flock, 8.0)
	postman.global_position = Vector3(0.5, 0.0, 0.5)
	var start: float = flock.birds[0].global_position.distance_to(postman.global_position)
	flock.step(STEP)
	_run(flock, 4.0)
	var bird: Bird = flock.birds[0]
	assert_ne(bird.state, Bird.State.LANDED)
	assert_gt(bird.global_position.distance_to(postman.global_position), start + 3.0, "elle s'éloigne")


# --- Critère : le villageois ne gêne jamais le facteur ---------------------------------------------


func test_the_villager_has_no_collision_that_can_block_the_postman() -> void:
	var root: Node3D = _path_root([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var villager: Villager = _villager(root)
	villager.step(STEP)
	assert_false((villager as Node) is CollisionObject3D, "ni corps, ni zone")
	assert_eq(villager.find_children("*", "CollisionObject3D", true, false).size(), 0)
	assert_eq(villager.find_children("*", "CollisionShape3D", true, false).size(), 0)
	assert_eq(villager.find_children("*", "CollisionPolygon3D", true, false).size(), 0)
	assert_eq(villager.find_children("*", "Area3D", true, false).size(), 0, "il ne déclenche aucune livraison")


func test_the_postman_walks_straight_through_the_villager() -> void:
	var root: Node3D = _path_root([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var villager: Villager = _villager(root)
	villager.speed = 0.0
	villager.step(STEP)
	var postman: Postman = (load("res://scenes/player/postman.tscn") as PackedScene).instantiate() as Postman
	postman.controlled = false
	root.add_child(postman)
	postman.global_position = Vector3(-2.0, 0.0, 0.0)
	postman.walk_direction = Vector3.RIGHT
	for _i: int in 60:
		await wait_physics_frames(1)
	assert_gt(postman.global_position.x, 0.5, "le facteur a traversé la place du villageois")


func test_the_scene_has_nothing_that_collides_but_the_postman() -> void:
	var scene: Node = autofree(PREVIEW.instantiate())
	add_child(scene)
	for node: Node in scene.find_children("*", "CollisionObject3D", true, false):
		assert_true(node is Postman, "seul le facteur est un corps : %s" % node.name)


# --- Le villageois suit son chemin -----------------------------------------------------------------


func test_the_villager_follows_the_path_and_pauses() -> void:
	var root: Node3D = _path_root([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var villager: Villager = _villager(root)
	villager.pause_offsets = PackedFloat32Array([4.0])
	villager.pause_seconds = 1.0
	villager.step(STEP)
	assert_almost_eq(villager.global_position.x, 0.0, 0.2)
	villager.step(1.0)
	assert_almost_eq(villager.global_position.x, 2.0, 0.1, "il marche")
	villager.step(1.0)
	assert_true(villager.is_paused, "pause à 4 m")
	assert_almost_eq(villager.global_position.x, 4.0, 0.1)
	villager.step(0.5)
	assert_almost_eq(villager.global_position.x, 4.0, 0.1, "il attend")
	villager.step(1.0)
	assert_false(villager.is_paused)
	villager.step(1.0)
	assert_gt(villager.global_position.x, 4.5, "il repart")


func test_the_villager_loops() -> void:
	var root: Node3D = _path_root([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var villager: Villager = _villager(root)
	villager.step(5.5)
	assert_lt(villager.offset, 2.0, "revenu au début")
	assert_false(villager.has_left)


func test_the_villager_can_leave_by_the_street() -> void:
	var root: Node3D = _path_root([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var villager: Villager = _villager(root, Villager.EndMode.LEAVE)
	watch_signals(villager)
	villager.step(6.0)
	assert_true(villager.has_left)
	assert_false(villager.visible)
	assert_signal_emitted(villager, "left")


func test_the_villager_can_walk_back() -> void:
	var root: Node3D = _path_root([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var villager: Villager = _villager(root, Villager.EndMode.PING_PONG)
	villager.step(6.0)
	assert_lt(villager.global_position.x, 9.0, "il revient sur ses pas")
	assert_gt(villager.global_position.x, 5.0)


# --- Critère : l'aperçu vit sans que personne touche aux commandes ------------------------------


func test_the_preview_lives_on_its_own() -> void:
	var scene: Node = autofree(PREVIEW.instantiate())
	add_child(scene)
	await wait_physics_frames(2)
	var villager: Villager = scene.get_node("Villager") as Villager
	var flock: BirdFlock = scene.get_node("Flock") as BirdFlock
	var postman: Postman = scene.get_node_or_null("Postman") as Postman
	assert_not_null(villager)
	assert_not_null(flock)
	assert_false(postman.controlled, "personne ne touche aux commandes")
	var before: Vector3 = villager.global_position
	await wait_physics_frames(120)
	assert_gt(villager.global_position.distance_to(before), 0.5, "le villageois marche")
	assert_gt(flock.birds.size(), 0, "les oiseaux sont là")
