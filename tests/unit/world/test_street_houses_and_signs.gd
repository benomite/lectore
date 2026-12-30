extends GutTest
## #362 : chaque maison de la place et des rues est un modèle peint (façade, porte, fenêtres, toit), jamais
## une boîte ; un nom de lieu est sur un petit panneau accroché au-dessus de sa porte ;
## le tableau des cartes et celui de la carte se tiennent à côté du bureau de poste.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const NEIGHBOUR_DISTANCE: float = 12.0
const MIN_DISTINCT_HEIGHTS: int = 3
const WALL_TOUCH: float = 0.06
const WIDEST_SIGN: float = 1.8
const BOARD_CLEARANCE: float = 0.5
const MODEL_FILES: Array[String] = ["maison_pierre_rosier", "maison_colombages", "maison_tourelle"]

var round_scene: RoundScene
var world: Node
var scenery: SquareScenery
var post_office: HeroBuilding


func before_each() -> void:
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.speaker = func(_text: String) -> void: pass
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)
	world = round_scene.get_node("Village/WorldView/World/PostOfficeSquare")
	scenery = world.get_node("Scenery") as SquareScenery
	post_office = world.get_node("PostOffice") as HeroBuilding


func _model_of(house: Node3D) -> Node3D:
	return house.get_node("Model") as Node3D


func _model_name(house: Node3D) -> String:
	return _model_of(house).scene_file_path.get_file().get_basename()


func _height_of(house: Node3D) -> float:
	return (_model_of(house).transform * HeroBuilding.mesh_bounds(_model_of(house))).size.y


func test_every_house_along_the_streets_is_a_painted_meshy_model() -> void:
	assert_gte(scenery.street_houses.size(), 8, "des maisons au bord des rues et de la place")
	for house: Node3D in scenery.street_houses:
		assert_true(MODEL_FILES.has(_model_name(house)), "%s : un modèle Meshy" % house.name)
		var meshes: Array[MeshInstance3D] = KitModel.meshes(_model_of(house))
		assert_gt(meshes.size(), 0, "%s : un modèle avec du volume" % house.name)
		for mesh: MeshInstance3D in meshes:
			assert_false(mesh.mesh is BoxMesh or mesh.mesh is PrismMesh, "%s : pas une boîte" % house.name)
			for surface: int in mesh.mesh.get_surface_count():
				assert_true(mesh.get_active_material(surface) is ShaderMaterial, "%s : peint à l'aquarelle avec sa propre peinture" % house.name)


func test_no_two_neighbouring_houses_look_the_same() -> void:
	var heights: Dictionary = {}
	for i: int in scenery.street_houses.size():
		heights[snappedf(_height_of(scenery.street_houses[i]), 0.01)] = true
		for j: int in range(i + 1, scenery.street_houses.size()):
			var a: Node3D = scenery.street_houses[i]
			var b: Node3D = scenery.street_houses[j]
			if a.global_position.distance_to(b.global_position) > NEIGHBOUR_DISTANCE:
				continue
			var same_model: bool = _model_name(a) == _model_name(b)
			var same_height: bool = is_equal_approx(_height_of(a), _height_of(b))
			assert_false(same_model and same_height, "%s et %s se ressemblent" % [a.name, b.name])
	assert_gte(heights.size(), MIN_DISTINCT_HEIGHTS, "les hauteurs varient")


func test_the_three_models_are_all_used() -> void:
	var used: Dictionary = {}
	for house: Node3D in scenery.street_houses:
		used[_model_name(house)] = true
	assert_eq(used.size(), MODEL_FILES.size())


func test_a_place_name_is_on_a_small_sign_above_the_door_that_leaves_the_front_visible() -> void:
	for place_id: String in VillageSigns.PLACE_IDS:
		var building: HeroBuilding = world.find_child(place_id, true, false) as HeroBuilding
		var board: MeshInstance3D = building.get_node("Board_Place_%s" % place_id) as MeshInstance3D
		var size: Vector3 = (board.mesh as BoxMesh).size
		assert_lte(size.x, WIDEST_SIGN, "%s : le panneau laisse voir la façade" % place_id)
		assert_lte(size.y, WIDEST_SIGN, "%s : un petit panneau" % place_id)
		assert_almost_eq(board.position.x, building.door().position.x, 0.01, "%s : accroché au-dessus de la porte" % place_id)
		assert_gt(board.position.y, 2.0, "%s : au-dessus de la porte, hors de portée du facteur" % place_id)
		var wall: float = building.front_of(Rect2(Vector2(board.position.x, board.position.y) - Vector2(size.x, size.y) * 0.5, Vector2(size.x, size.y)))
		assert_almost_eq(board.position.z - size.z * 0.5, wall, WALL_TOUCH, "%s : le panneau est contre le mur" % place_id)


func test_no_big_post_or_plank_stands_in_front_of_a_place() -> void:
	for place_id: String in VillageSigns.PLACE_IDS:
		assert_null(round_scene.signs().get_node_or_null("PlacePost_%s" % place_id), "%s : plus de planche sur poteau" % place_id)
	for board: MeshInstance3D in round_scene.signs().boards():
		if String(board.name).begins_with("Board_Place_"):
			assert_lte((board.mesh as BoxMesh).size.x, WIDEST_SIGN)


func test_the_notice_and_postcard_boards_stand_beside_the_post_office() -> void:
	var bounds: AABB = post_office.model_node().transform * HeroBuilding.mesh_bounds(post_office.model_node())
	var map_board: Node3D = post_office.get_node("MapBoard") as Node3D
	var postcard_board: Node3D = round_scene.board()
	assert_lt(postcard_board.position.x + _half_panel(postcard_board), bounds.position.x - BOARD_CLEARANCE, "le tableau des cartes est à gauche du bâtiment")
	assert_gt(map_board.position.x - _half_panel(map_board), bounds.end.x + BOARD_CLEARANCE, "le tableau de la carte est à droite du bâtiment")


func _half_panel(board: Node3D) -> float:
	var widest: float = 0.0
	for child: Node in board.find_children("Backing", "MeshInstance3D", true, false):
		widest = maxf(widest, ((child as MeshInstance3D).mesh as BoxMesh).size.x)
	return widest * 0.5
