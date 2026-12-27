extends GutTest
## #211 : la place vue en vraie tournée. Le sol montre ses pavés peints (rues comprises) ; une ombre au
## sol se lit comme l'ombre douce de ce qui est au-dessus, pas comme une flaque ; rien ne flotte : les
## tableaux du bureau de poste sont des panneaux de bois peints plantés au sol, la carte porte un dessin,
## et les oiseaux sont posés ou partent hors de l'image au lieu de rester suspendus dans le ciel.

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")
const SAMPLE_STEP: int = 16
## Le sol lavé garde au moins cette part du contraste des pavés peints (à 0,85, il n'en restait que 15 %).
const MIN_COBBLE_CONTRAST: float = 0.65
## Le sol est la surface la plus calme (#251) : des pavés plus petits que ceux d'un mur, et plus pâles que la peinture.
const MAX_GROUND_TILE_SIZE: float = 2.5
const MAX_CLOUD_STRENGTH: float = 0.12
## Une ombre au sol assombrit sans éteindre : sa luminance, rapportée au sol au soleil.
const SHADOW_DARKNESS: Vector2 = Vector2(0.5, 0.85)
## Écart maximal de teinte entre l'ombre et le sol au soleil (bleu gagné sur le rouge) : au-delà, l'ombre
## change de couleur et se lit comme de l'eau.
const MAX_SHADOW_HUE_SHIFT: float = 0.35

var _images: Dictionary = {}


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


static func _luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _param(mat: ShaderMaterial, param: StringName, fallback: Variant) -> Variant:
	var value: Variant = mat.get_shader_parameter(param)
	return fallback if value == null else value


## Moyenne (x) et écart-type (y) de la luminance que peint un matériau `PaintedFace` (peinture x teinte,
## puis lavis), lus dans l'image source de la peinture.
func _albedo_stats(mat: ShaderMaterial) -> Vector2:
	var painting: Texture2D = mat.get_shader_parameter(&"painting") as Texture2D
	var path: String = painting.resource_path
	if not _images.has(path):
		_images[path] = Image.load_from_file(ProjectSettings.globalize_path(path))
	var image: Image = _images[path] as Image
	var tint: Color = _param(mat, &"tint", Color.WHITE)
	var wash: float = float(_param(mat, &"wash", 0.0))
	var wash_color: Color = _param(mat, &"wash_color", Color.WHITE)
	var values: PackedFloat32Array = PackedFloat32Array()
	for y: int in range(0, image.get_height(), SAMPLE_STEP):
		for x: int in range(0, image.get_width(), SAMPLE_STEP):
			var p: Color = image.get_pixel(x, y)
			values.append(_luminance(Color(p.r * tint.r, p.g * tint.g, p.b * tint.b).lerp(wash_color, wash)))
	var mean: float = 0.0
	for v: float in values:
		mean += v
	mean /= float(values.size())
	var variance: float = 0.0
	for v: float in values:
		variance += (v - mean) * (v - mean)
	return Vector2(mean, sqrt(variance / float(values.size())))


## La lumière en paliers du shader `painted_face` (fonction `light()`) pour une face éclairée à `lit`.
static func _band(lit: float, steps: int, softness: float) -> float:
	var scaled: float = lit * float(steps)
	var band: float = (floorf(scaled) + smoothstep(0.5 - softness, 0.5 + softness, scaled - floorf(scaled))) / float(steps)
	return clampf(band, 0.0, 1.0)


## La lumière que reçoit le sol plat (`DIFFUSE_LIGHT` du shader) sous `sun`, à l'ombre portée `attenuation`
## (1 : plein soleil, 0 : à l'ombre).
func _ground_light(mat: ShaderMaterial, sun: DirectionalLight3D, attenuation: float) -> Color:
	var to_light: Vector3 = sun.global_transform.basis.z
	var wrap: float = float(_param(mat, &"light_wrap", 0.0))
	var facing: float = (to_light.y + wrap) / (1.0 + wrap)
	var weight: float = float(_param(mat, &"shadow_weight", 1.0))
	var lit: float = clampf(facing, 0.0, 1.0) * lerpf(1.0, attenuation, weight)
	var band: float = _band(lit, int(_param(mat, &"light_steps", 2)), float(_param(mat, &"step_softness", 0.04)))
	var strength: float = float(_param(mat, &"sun_strength", 0.8))
	var sun_color: Color = sun.light_color * sun.light_energy * strength
	var shadow: Color = _param(mat, &"shadow_color", Color(0.52, 0.48, 0.78))
	return shadow.lerp(sun_color, band)


# --- Les pavés de la place ------------------------------------------------------------------------

func test_the_square_shows_its_painted_cobbles() -> void:
	var raw: Vector2 = _albedo_stats(PaintedFace.material(PaintedFace.GROUND))
	var world: Node3D = await _village()
	var ground: ShaderMaterial = (world.get_node("Ground") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	assert_eq(ground.shader, PaintedFace.SHADER, "le sol est en face peinte")
	assert_eq((ground.get_shader_parameter(&"painting") as Texture2D).resource_path, PaintedFace.KINDS[PaintedFace.GROUND]["texture"], "les pavés de Gemini")
	var washed: Vector2 = _albedo_stats(ground)
	assert_gte(washed.y, raw.y * MIN_COBBLE_CONTRAST, "les pavés restent lisibles (contraste %.3f sur %.3f) ; un lavis plus fort les efface en aplat beige" % [washed.y, raw.y])
	assert_gt(washed.x, raw.x, "le lavis éclaircit un peu le sol (%.2f → %.2f)" % [raw.x, washed.x])


func test_the_ground_is_the_calmest_surface_with_small_pale_stones() -> void:
	assert_lte(float(PaintedFace.KINDS[PaintedFace.GROUND]["tile_size"]), MAX_GROUND_TILE_SIZE, "pavés de la place plus petits")
	assert_lte(float(KitPainter.FAMILIES[KitPainter.GROUND]["tile_size"]), MAX_GROUND_TILE_SIZE, "pavés des rues plus petits")
	var raw: Vector2 = _albedo_stats(PaintedFace.material(PaintedFace.GROUND))
	var washed: Vector2 = _albedo_stats(PaintedFace.washed_ground())
	assert_gt(washed.x, raw.x + 0.02, "pavés plus pâles que leur peinture (%.2f → %.2f)" % [raw.x, washed.x])


func test_cloud_shadows_are_a_faint_veil() -> void:
	assert_lte(SquareDressing.CLOUD_STRENGTH, MAX_CLOUD_STRENGTH, "les nuages ne posent pas de taches grises")


func test_the_street_roads_are_painted_cobbles_not_red_brown_slabs() -> void:
	var world: Node3D = await _village()
	var scenery: SquareScenery = world.get_node("Scenery") as SquareScenery
	assert_gt(scenery.streets.size(), 0)
	for street: Node3D in scenery.streets:
		for part: String in ["Straight", "Bend"]:
			for tile: Node in street.get_node(part).get_children():
				if tile.get_meta(&"kit", "") != SquareScenery.ROAD_TILE:
					continue
				var mat: ShaderMaterial = (tile as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
				var where: String = "%s/%s/%s" % [street.name, part, tile.name]
				assert_eq(mat.shader, KitPainter.SHADER, "%s : la chaussée est peinte à l'aquarelle du kit" % where)
				assert_eq((mat.get_shader_parameter(&"painting") as Texture2D).resource_path, KitPainter.FAMILIES[KitPainter.GROUND]["texture"], "%s : les pavés peints" % where)


# --- Les ombres au sol ----------------------------------------------------------------------------

func test_a_shadow_on_the_ground_is_a_soft_darker_ground_not_a_blue_puddle() -> void:
	var world: Node3D = await _village()
	var ground: ShaderMaterial = (world.get_node("Ground") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	var sun: DirectionalLight3D = world.get_node("Sun") as DirectionalLight3D
	var lit: Color = _ground_light(ground, sun, 1.0)
	var shade: Color = _ground_light(ground, sun, 0.0)
	var darkness: float = _luminance(shade) / _luminance(lit)
	assert_between(darkness, SHADOW_DARKNESS.x, SHADOW_DARKNESS.y, "l'ombre assombrit le sol sans l'éteindre (%.2f)" % darkness)
	var shift: float = shade.b / lit.b - shade.r / lit.r
	assert_lt(shift, MAX_SHADOW_HUE_SHIFT, "l'ombre garde la couleur du sol, à peine plus froide (écart %.2f) : sinon elle se lit comme une flaque" % shift)
	# Le bord de l'ombre suit le flou de l'ombre portée, sans marche nette.
	var worst: float = 0.0
	for i: int in 100:
		var a: float = float(i) / 100.0
		worst = maxf(worst, absf(_ground_light(ground, sun, a + 0.01).get_luminance() - _ground_light(ground, sun, a).get_luminance()))
	assert_lt(worst, 0.06, "le bord de l'ombre est doux (saut %.2f)" % worst)


func test_the_old_blue_violet_ground_shadow_would_read_as_water() -> void:
	# Garde-fou du test précédent : l'ombre bleu-violet des murs, posée sur le sol, change de teinte.
	var world: Node3D = await _village()
	var sun: DirectionalLight3D = world.get_node("Sun") as DirectionalLight3D
	var old: ShaderMaterial = PaintedFace.washed_ground()
	old.set_shader_parameter(&"shadow_color", Color(0.52, 0.48, 0.78))
	old.set_shader_parameter(&"step_softness", 0.04)
	var lit: Color = _ground_light(old, sun, 1.0)
	var shade: Color = _ground_light(old, sun, 0.0)
	assert_gt(shade.b / lit.b - shade.r / lit.r, MAX_SHADOW_HUE_SHIFT, "l'ancienne ombre virait au bleu")


func test_cloud_shadows_only_veil_the_square() -> void:
	var world: Node3D = await _village()
	var light: MovingLight = (world as SquareDressing).light
	assert_not_null(light, "la lumière bouge sur la place")
	var veil: Color = Color.WHITE.lerp(light.shadow_color, light.cloud_strength)
	assert_gt(_luminance(veil), 0.85, "un nuage voile le sol (%.2f) sans y poser une grande tache grise" % _luminance(veil))


# --- Rien ne flotte ---------------------------------------------------------------------------------

func _world_aabb(mesh: MeshInstance3D) -> AABB:
	return mesh.global_transform * mesh.get_aabb()


func _assert_stands_on_the_ground(board: Node3D, label: String) -> void:
	assert_almost_eq(board.global_position.y, 0.0, 0.01, "%s : son pied est au sol" % label)
	var posts: int = 0
	for child: Node in board.get_children():
		if not String(child.name).begins_with("Post"):
			continue
		posts += 1
		var box: AABB = _world_aabb(child as MeshInstance3D)
		assert_almost_eq(box.position.y, 0.0, 0.01, "%s/%s est planté dans le sol" % [label, child.name])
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
		assert_lt(_luminance(tint), 0.5, "l'emplacement %s est un creux de bois, pas un rectangle blanc" % id)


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
