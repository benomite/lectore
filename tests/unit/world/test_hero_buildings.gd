extends GutTest
## #240 : la poste et les maisons des trois habitants sont les modèles Meshy peints à la main, vus dans la
## vraie tournée (`round.tscn`).

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const MODELS: Dictionary = {
	"PostOffice": "res://assets/models/meshy/bureau_de_poste.glb",
	"Houses/HouseA": "res://assets/models/meshy/boulangerie_mme_farine.glb",
	"Houses/HouseB": "res://assets/models/meshy/atelier_zoe.glb",
	"Houses/HouseC": "res://assets/models/meshy/maison_papi_gaston.glb",
	"Houses/HouseD": "res://assets/models/meshy/moulin.glb",
	"Houses/HouseE": "res://assets/models/meshy/ferme.glb",
	"Houses/HouseF": "res://assets/models/meshy/bibliotheque.glb",
}
const ZONES: Dictionary = {
	"PostOffice": "PostOfficeZone",
	"Houses/HouseA": "HouseAZone",
	"Houses/HouseB": "HouseBZone",
	"Houses/HouseC": "HouseCZone",
	"Houses/HouseD": "HouseDZone",
	"Houses/HouseE": "HouseEZone",
	"Houses/HouseF": "HouseFZone",
}
const MIN_HEIGHT_IN_POSTMEN: float = 2.0
const MAX_HEIGHT_IN_POSTMEN: float = 3.5
const GROUND_TOLERANCE: float = 0.01
const MAX_WALK_TICKS: int = 900
const ARRIVED: float = 0.3

var round_scene: RoundScene
var world: Node3D


func before_each() -> void:
	round_scene = ROUND.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.speaker = func(_t: String) -> void: pass
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(3)
	world = round_scene.find_child("PostOfficeSquare", true, false) as Node3D


func _hero(path: String) -> HeroBuilding:
	return world.get_node(path) as HeroBuilding


func _world_bounds(hero: HeroBuilding) -> AABB:
	return hero.model_node().global_transform * HeroBuilding.mesh_bounds(hero.model_node())


func _postman_height() -> float:
	return ((round_scene.postman().get_node("Model/Sprite") as PaintedSprite).size.y)


func test_the_post_office_and_the_six_houses_are_the_meshy_models() -> void:
	for path: String in MODELS:
		var hero: HeroBuilding = _hero(path)
		assert_not_null(hero, "%s est un bâtiment vedette" % path)
		assert_eq(hero.model.resource_path, MODELS[path], "%s porte son modèle" % path)
		assert_null(hero.get_node_or_null("Banner"), "%s : aucun module du kit posé devant le modèle" % path)


func test_each_building_stands_on_the_ground_at_a_believable_size() -> void:
	var postman: float = _postman_height()
	var office: float = _world_bounds(_hero("PostOffice")).size.y
	for path: String in MODELS:
		var bounds: AABB = _world_bounds(_hero(path))
		assert_almost_eq(bounds.position.y, 0.0, GROUND_TOLERANCE, "%s : ni flottant ni enfoncé" % path)
		assert_between(bounds.size.y, postman * MIN_HEIGHT_IN_POSTMEN, postman * MAX_HEIGHT_IN_POSTMEN, "%s : à la taille du facteur" % path)
		if path != "PostOffice":
			assert_gt(office, bounds.size.y, "la poste domine %s" % path)


func test_the_collision_covers_the_building_and_the_door_stands_in_front_of_it() -> void:
	for path: String in MODELS:
		var hero: HeroBuilding = _hero(path)
		var door: Vector3 = hero.door().position
		assert_lt(absf(door.x), hero.facade_half_width(), "%s : la porte est sur la façade" % path)
		assert_between(door.z, Building.DOOR_STANDOFF, Building.DOOR_STANDOFF + 0.5, "%s : devant la façade, sur la place" % path)
		var bounds: AABB = _world_bounds(hero)
		var box: BoxShape3D = (hero.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
		assert_almost_eq(box.size.y, bounds.size.y, 0.01, "%s : la collision a la hauteur du modèle" % path)


func test_the_postman_walks_to_each_door_and_the_round_sees_him_there() -> void:
	var postman: Postman = round_scene.postman()
	postman.controlled = false
	for path: String in MODELS:
		var hero: HeroBuilding = _hero(path)
		postman.global_position = (world.get_node("CameraZones/" + ZONES[path]) as Node3D).global_position
		await wait_physics_frames(2)
		var goal: Vector3 = hero.door().global_position
		for tick: int in MAX_WALK_TICKS:
			var to_goal: Vector3 = goal - postman.global_position
			to_goal.y = 0.0
			if to_goal.length() < ARRIVED:
				break
			postman.walk_direction = to_goal.normalized()
			await wait_physics_frames(1)
		postman.walk_direction = Vector3.ZERO
		assert_eq(round_scene.door_near_postman(), String(hero.name), "%s : le facteur arrive à la porte" % path)


func test_the_models_keep_their_own_painting_lit_like_the_kit_houses() -> void:
	for path: String in MODELS:
		var meshes: Array[MeshInstance3D] = KitModel.meshes(_hero(path).model_node())
		assert_gt(meshes.size(), 0, path)
		for mesh: MeshInstance3D in meshes:
			for surface: int in mesh.mesh.get_surface_count():
				var painting: Texture2D = (mesh.mesh.surface_get_material(surface) as BaseMaterial3D).albedo_texture
				var material: ShaderMaterial = mesh.get_surface_override_material(surface) as ShaderMaterial
				assert_not_null(material, "%s : plus de matériau brillant d'origine" % path)
				assert_eq(material.shader, KitPainter.SHADER, "%s : la lumière aquarelle des maisons du kit" % path)
				assert_true(material.get_shader_parameter(&"painted_in_uv"), "%s : sa peinture suit ses UV" % path)
				assert_eq(material.get_shader_parameter(&"painting"), painting, "%s : sa propre peinture" % path)
				assert_eq(float(material.get_shader_parameter(&"palette_mix")), 0.0, "%s : sans la palette du kit" % path)


func test_no_text_is_drawn_in_the_buildings() -> void:
	for path: String in MODELS:
		assert_eq(_hero(path).find_children("*", "Label3D", true, false).size(), 0, "%s : les mots restent sur leurs étiquettes" % path)


func test_every_model_is_closed_all_around() -> void:
	for path: String in MODELS:
		var open_edges: int = 0
		for mesh: MeshInstance3D in KitModel.meshes(_hero(path).model_node()):
			for surface: int in mesh.mesh.get_surface_count():
				open_edges += _open_edges(mesh.mesh.surface_get_arrays(surface))
		assert_eq(open_edges, 0, "%s : aucun trou, aucune face manquante" % path)


func _open_edges(arrays: Array) -> int:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var welded: PackedInt32Array = PackedInt32Array()
	welded.resize(vertices.size())
	var by_position: Dictionary = {}
	for i: int in vertices.size():
		var key: Vector3i = Vector3i((vertices[i] * 10000.0).round())
		if not by_position.has(key):
			by_position[key] = by_position.size()
		welded[i] = by_position[key]
	var faces_per_edge: Dictionary = {}
	for t: int in range(0, indices.size(), 3):
		for k: int in 3:
			var a: int = welded[indices[t + k]]
			var b: int = welded[indices[t + (k + 1) % 3]]
			var edge: Vector2i = Vector2i(mini(a, b), maxi(a, b))
			faces_per_edge[edge] = int(faces_per_edge.get(edge, 0)) + 1
	var open: int = 0
	for edge: Vector2i in faces_per_edge:
		if faces_per_edge[edge] == 1:
			open += 1
	return open
