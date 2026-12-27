extends GutTest
## #226 : les rues et les maisons du décor de la place sont faites avec le kit Kenney. Aucune maison n'est une
## image sur une carte ni une boîte unie ; les rues qui quittent la place ont leur chaussée et leurs
## trottoirs bordés du kit ; les rangées du fond ne cachent le facteur depuis aucun plan de caméra de la
## tournée.

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
## La tête du facteur, au-dessus de ses pieds.
const POSTMAN_HEAD: float = 1.6

var round_scene: RoundScene
var world: Node3D
var postman: Postman
var camera: GuidedCamera
var scenery: SquareScenery


func before_each() -> void:
	round_scene = ROUND.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.speaker = func(_t: String) -> void: pass
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(3)
	world = round_scene.find_child("PostOfficeSquare", true, false) as Node3D
	postman = world.get_node("Postman") as Postman
	camera = world.get_node("Camera") as GuidedCamera
	scenery = world.get_node("Scenery") as SquareScenery


func _meshes(root: Node) -> Array[Node]:
	var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		found.append(root)
	return found


func _house_box(house: Node3D) -> AABB:
	var box: AABB
	var first: bool = true
	for node: Node in _meshes(house):
		var instance: MeshInstance3D = node as MeshInstance3D
		var part: AABB = instance.global_transform * instance.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


func test_no_house_of_the_scenery_is_a_card_or_a_plain_box() -> void:
	assert_gte(scenery.backdrop_houses.size(), 20, "les rues et deux rangées de maisons au fond")
	for house: Node3D in scenery.backdrop_houses:
		assert_eq(house.find_children("*", "Sprite3D", true, false).size(), 0, "%s : pas d'image sur une carte" % house.name)
		var kit_pieces: int = 0
		for node: Node in _meshes(house):
			var instance: MeshInstance3D = node as MeshInstance3D
			assert_false(instance.mesh is QuadMesh or instance.mesh is PlaneMesh, "%s/%s : pas une carte" % [house.name, instance.name])
			# Le seul volume simple : le pignon (un prisme qui ferme le haut du mur), jamais un mur ni un toit.
			# Il ne se reconnaît pas à son nom (Godot renomme le second pignon) mais à sa forme : un prisme mince.
			assert_false(instance.mesh is BoxMesh, "%s/%s : un mur ou un toit est un module du kit, pas une boîte" % [house.name, instance.name])
			if instance.mesh is PrismMesh:
				assert_lte((instance.mesh as PrismMesh).size.z, 0.15, "%s/%s : un prisme mince (un pignon), pas un toit" % [house.name, instance.name])
		for piece: Node in house.get_node("Model").get_children():
			if piece.has_meta(&"kit"):
				kit_pieces += 1
		assert_gt(kit_pieces, 20, "%s : assemblée de modules du kit" % house.name)


func test_the_back_rows_are_two_rows_of_kit_houses_behind_the_square() -> void:
	for row: Dictionary in SquareScenery.BACK_ROWS:
		var found: int = 0
		for house: Node3D in scenery.backdrop_houses:
			if String(house.name).begins_with(String(row["name"])):
				found += 1
				assert_lt(house.global_position.z, -25.0, "%s : loin derrière la place" % house.name)
		assert_eq(found, int(row["count"]), "la rangée %s est complète" % row["name"])
	assert_gte(SquareScenery.BACK_ROWS.size(), 2)


func test_the_streets_have_kit_roads_with_curbs_on_both_sides() -> void:
	assert_eq(scenery.streets.size(), SquareScenery.STREETS.size())
	for street: Node3D in scenery.streets:
		for part: String in ["Straight", "Bend"]:
			var roads: Array[float] = []
			var curbs: Array[float] = []
			for tile: Node in street.get_node(part).get_children():
				assert_true(tile is MeshInstance3D, "%s/%s : une dalle du kit" % [street.name, part])
				var x: float = (tile as Node3D).position.x
				match String(tile.get_meta(&"kit", "")):
					SquareScenery.ROAD_TILE:
						roads.append(x)
					SquareScenery.CURB_TILE:
						curbs.append(x)
					_:
						fail_test("%s/%s/%s : ni chaussée ni trottoir" % [street.name, part, tile.name])
			assert_gt(roads.size(), 10, "%s/%s : de la chaussée" % [street.name, part])
			assert_eq(roads.size(), curbs.size(), "%s/%s : autant de trottoir que de chaussée" % [street.name, part])
			assert_true(curbs.min() < roads.min() and curbs.max() > roads.max(), "%s/%s : un trottoir de chaque côté de la chaussée" % [street.name, part])


func test_the_curb_is_higher_than_the_road() -> void:
	var road: Mesh = scenery._tile_mesh(SquareScenery.ROAD_TILE)
	var curb: Mesh = scenery._tile_mesh(SquareScenery.CURB_TILE)
	assert_gt(curb.get_aabb().size.y, road.get_aabb().size.y, "le trottoir est plus haut que la chaussée : c'est une bordure")


func test_the_back_rows_never_hide_the_postman_from_any_camera_zone() -> void:
	var boxes: Array[AABB] = []
	for house: Node3D in scenery.backdrop_houses:
		boxes.append(_house_box(house))
	assert_eq(boxes.size(), scenery.backdrop_houses.size())
	postman.controlled = false
	postman.walk_direction = Vector3.ZERO
	var checked: int = 0
	for node: Node in world.get_node("CameraZones").get_children():
		var zone: CameraZone = node as CameraZone
		postman.global_position = zone.global_position
		await wait_physics_frames(90)
		assert_eq(camera.zone(), zone, "%s : le plan est pris" % zone.name)
		var head: Vector3 = postman.global_position + Vector3.UP * POSTMAN_HEAD
		var feet: Vector3 = postman.global_position + Vector3.UP * 0.2
		for i: int in boxes.size():
			for target: Vector3 in [head, feet]:
				var hit: Variant = boxes[i].intersects_segment(camera.global_position, target)
				assert_null(hit, "%s : %s cache le facteur" % [zone.name, scenery.backdrop_houses[i].name])
		checked += 1
	assert_gte(checked, 3, "chaque plan de caméra est vérifié")
