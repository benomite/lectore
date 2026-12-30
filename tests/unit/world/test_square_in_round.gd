extends GutTest

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")



func _village() -> Node3D:
	var root: Control = VILLAGE.instantiate() as Control
	add_child_autofree(root)
	await wait_physics_frames(2)
	return root.get_node("WorldView/World/PostOfficeSquare") as Node3D


func _round() -> RoundScene:
	var scene: RoundScene = ROUND.instantiate() as RoundScene
	scene.autostart = false
	scene.speaker = func(_t: String) -> void: pass
	scene.wait_for_speech = false
	add_child_autofree(scene)
	await wait_physics_frames(2)
	return scene





func _world_aabb(mesh: MeshInstance3D) -> AABB:
	return mesh.global_transform * mesh.get_aabb()


func _assert_stands_on_the_ground(board: Node3D, label: String) -> void:
	var ground: float = VillageRelief.height_at(Vector2(board.global_position.x, board.global_position.z))
	assert_almost_eq(board.global_position.y, ground, 0.01, "%s : son pied est au sol" % label)
	var posts: int = 0
	for child: Node in board.get_children():
		if not String(child.name).begins_with("Post"):
			continue
		posts += 1
		var box: AABB = _world_aabb(child as MeshInstance3D)
		assert_almost_eq(box.position.y, ground, 0.01, "%s/%s est planté dans le sol" % [label, child.name])
	assert_eq(posts, 2, "%s : deux poteaux" % label)
	var backing: AABB = _world_aabb(board.get_node("Backing") as MeshInstance3D)
	var post_top: float = _world_aabb(board.get_node("Post0") as MeshInstance3D).end.y
	assert_gte(post_top, backing.end.y, "%s : les poteaux portent le panneau jusqu'en haut" % label)
	assert_not_null(board.get_node_or_null("Roof"), "%s : un auvent" % label)


func _assert_painted(node: Node, label: String) -> void:
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 0, "%s : des pièces" % label)
	for child: Node in meshes:
		var mesh: MeshInstance3D = child as MeshInstance3D
		var mat: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
		assert_null(mesh.material_override, "%s/%s : pas d'aplat de couleur" % [label, mesh.name])
		assert_not_null(mat, "%s/%s : une face peinte" % [label, mesh.name])
		if mat != null:
			assert_eq(mat.shader, PaintedFace.SHADER, "%s/%s : une face peinte" % [label, mesh.name])
			assert_not_null(mat.get_shader_parameter(&"painting"), "%s/%s : sa peinture" % [label, mesh.name])


func _assert_beside_the_facade(board: Node3D, office: Building, label: String) -> void:
	var local: Vector3 = office.to_local(board.global_position)
	var facade: float = office.facade_half_width()
	assert_gt(absf(local.x), facade, "%s : à côté de la façade, pas devant ses fenêtres" % label)
	assert_between(local.z, 0.0, 1.0, "%s : contre la façade, pas au milieu de la place" % label)


func test_the_postcard_board_is_a_painted_board_standing_on_the_ground() -> void:
	var scene: RoundScene = await _round()
	var office: Building = scene.get_node("Village/WorldView/World/PostOfficeSquare/PostOffice") as Building
	var board: PostcardBoard = scene.board()
	_assert_stands_on_the_ground(board, "le tableau des cartes")
	_assert_beside_the_facade(board, office, "le tableau des cartes")
	_assert_painted(board, "le tableau des cartes")


func test_an_empty_postcard_board_shows_painted_empty_slots() -> void:
	var scene: RoundScene = await _round()
	var board: PostcardBoard = scene.board()
	var cards: Array = [{"id": "a"}, {"id": "b"}, {"id": "c"}, {"id": "d"}]
	board.show_found([], cards)
	assert_eq(board.empty.size(), 4)
	_assert_stands_on_the_ground(board, "le tableau vide")
	_assert_painted(board, "le tableau vide")
	var backing: AABB = _world_aabb(board.get_node("Backing") as MeshInstance3D)
	for id: String in ["a", "b", "c", "d"]:
		var slot: AABB = _world_aabb(board.get_node("Empty_%s" % id) as MeshInstance3D)
		assert_true(backing.grow(0.05).encloses(slot), "l'emplacement %s est sur le panneau" % id)
		var tint: Color = ((board.get_node("Empty_%s" % id) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).get_shader_parameter(&"tint")
		assert_lt(tint.get_luminance(), 0.5, "l'emplacement %s est un creux de bois, pas un rectangle blanc" % id)


func test_the_map_board_is_a_painted_board_with_a_drawn_map() -> void:
	var scene: RoundScene = await _round()
	var office: Building = scene.get_node("Village/WorldView/World/PostOfficeSquare/PostOffice") as Building
	var map_board: Node3D = office.get_node("MapBoard") as Node3D
	_assert_stands_on_the_ground(map_board, "le tableau de la carte")
	_assert_beside_the_facade(map_board, office, "le tableau de la carte")
	_assert_painted(map_board, "le tableau de la carte")
	var sheet: AABB = _world_aabb(map_board.get_node("Sheet") as MeshInstance3D)
	var colors: Dictionary = {}
	for child: Node in map_board.get_children():
		if String(child.name) in ["Sheet", "Backing", "Roof", "Post0", "Post1"] or String(child.name).begins_with("Frame"):
			continue
		var mark: MeshInstance3D = child as MeshInstance3D
		if mark == null:
			continue
		assert_true(sheet.grow(0.02).encloses(_world_aabb(mark)), "%s est dessiné sur la feuille" % mark.name)
		colors[(mark.get_surface_override_material(0) as ShaderMaterial).get_shader_parameter(&"tint")] = true
	assert_gte(colors.size(), 4, "la feuille porte une carte (rivière, rue, maisons, jardin), pas un rectangle vide")


func test_the_square_flock_is_already_landed_when_the_round_starts() -> void:
	# Regardé dès l'ouverture, avant le premier pas : ensuite, un oiseau trop près du facteur s'envole.
	var root: Control = VILLAGE.instantiate() as Control
	add_child_autofree(root)
	var world: Node3D = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	var flock: BirdFlock = (world as SquareDressing).flock
	assert_gt(flock.birds.size(), 0)
	for bird: Bird in flock.birds:
		assert_eq(bird.state, Bird.State.LANDED, "%s est posé, pas suspendu dans le ciel" % bird.name)
		assert_almost_eq(bird.global_position.y, 0.0, 0.01, "%s est au sol" % bird.name)


func test_a_bird_with_nowhere_to_land_leaves_the_picture_instead_of_hanging_in_the_sky() -> void:
	var root: Node3D = autofree(Node3D.new())
	add_child(root)
	var postman: Node3D = Node3D.new()
	root.add_child(postman)
	postman.global_position = Vector3(0.0, 0.0, 20.0)
	var flock: BirdFlock = BirdFlock.new()
	flock.count = 1
	flock.auto_step = false
	flock.arrive_flying = false
	flock.escape_distance = 12.0
	var perches: Node3D = Node3D.new()
	perches.name = "Perches"
	flock.add_child(perches)
	var marker: Node3D = Node3D.new()
	perches.add_child(marker)
	root.add_child(flock)
	flock.set_postman(postman)
	var bird: Bird = flock.birds[0]
	assert_eq(bird.state, Bird.State.LANDED)
	postman.global_position = Vector3(0.5, 0.0, 0.5)
	for _i: int in 300:
		flock.step(1.0 / 30.0)
	assert_eq(bird.state, Bird.State.HOVERING, "plus aucun perchoir : il est parti")
	assert_false(bird.visible, "parti hors de l'image, il ne reste pas comme une tache sombre dans le ciel")
	# Le facteur s'éloigne : l'oiseau revient en volant et se pose.
	postman.global_position = Vector3(0.0, 0.0, 30.0)
	flock.step(1.0 / 30.0)
	assert_true(bird.visible, "il revient en volant")
	for _i: int in 300:
		flock.step(1.0 / 30.0)
	assert_eq(bird.state, Bird.State.LANDED, "il se repose")
	assert_true(bird.visible)
