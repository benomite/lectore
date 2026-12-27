extends GutTest
## #175 : la place habillée. Faces peintes sur tous les volumes (maisons, toits, sol, arbres), un
## villageois, des oiseaux, du vent dans les arbres et une lumière qui bouge, sans gêner le facteur ;
## les mots restent nets (test_watercolor_text.gd) et la tournée tourne toujours (test_round.gd).

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")

var root: Control
var world: Node3D
var dressing: SquareDressing


func before_each() -> void:
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	dressing = world as SquareDressing
	await wait_physics_frames(3)


func _painted(mesh: MeshInstance3D) -> bool:
	var mat: Material = mesh.get_surface_override_material(0)
	return mat is ShaderMaterial and (mat as ShaderMaterial).shader == PaintedFace.SHADER


func test_the_world_is_dressed() -> void:
	assert_not_null(dressing, "la racine du monde est le script d'habillage")


func test_ground_is_painted_face() -> void:
	assert_true(_painted(world.get_node("Ground") as MeshInstance3D), "le sol est en face peinte")


func test_every_house_volume_and_roof_is_painted_face() -> void:
	var buildings: Array[Node] = [world.get_node("PostOffice")]
	buildings.append_array(world.get_node("Houses").get_children())
	assert_eq(buildings.size(), 4)
	for building: Node in buildings:
		assert_true((building as Building).painted_volume, "%s est habillé" % building.name)
		assert_true(building is HeroBuilding, "%s est un bâtiment vedette" % building.name)
		assert_null(building.get_node_or_null("Walls"), "%s : plus de boîte de murs" % building.name)
		assert_null(building.get_node_or_null("Roof"), "%s : plus de prisme de toit" % building.name)


func test_trees_are_kit_models_that_sway_in_watercolor() -> void:
	assert_gt(dressing.trees.size(), 2, "des arbres sur la place")
	assert_eq(dressing.sways.size(), dressing.trees.size(), "chaque arbre a son vent")
	for tree: Node3D in dressing.trees:
		var meshes: Array[MeshInstance3D] = KitModel.meshes(tree.get_node("Model"))
		assert_gt(meshes.size(), 0, "%s : un modèle du kit" % tree.name)
		for mesh: MeshInstance3D in meshes:
			var mat: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
			assert_not_null(mat, "%s : le vent est sur le feuillage" % tree.name)
			assert_eq(mat.shader, KitPainter.SHADER, "%s : l'arbre est peint à l'aquarelle du kit" % tree.name)
			assert_gt(float(mat.get_shader_parameter(&"strength")), 0.0, "le vent souffle sur le feuillage")
			assert_not_null(mat.get_shader_parameter(&"kit_palette"), "%s : la palette du kit nuance la peinture" % tree.name)
		var height: float = (tree.get_node("Model") as Node3D).scale.y * meshes[0].get_aabb().size.y
		assert_gt(height, 4.0, "%s : un arbre de place, plus haut qu'une maison basse" % tree.name)


func test_every_tree_is_a_round_deciduous_crown_never_a_pointed_pine() -> void:
	for tree: Node3D in dressing.trees:
		var model: Node3D = tree.get_node("Model") as Node3D
		var radius_by_height: Dictionary = _radius_by_height_tenth(KitModel.meshes(model)[0])
		var widest: float = _widest(radius_by_height)
		assert_gt(float(radius_by_height[9]), 0.3 * widest, "%s : le sommet est arrondi, pas une pointe de sapin" % tree.name)
		assert_gt(float(radius_by_height[4]), 0.9 * widest, "%s : la couronne est la plus large vers le milieu" % tree.name)


func test_trees_leave_the_postman_and_the_doors_in_the_open() -> void:
	var clear_spots: Array[Vector3] = [(world.get_node("Postman") as Node3D).global_position]
	for building: Building in _buildings(world):
		clear_spots.append(building.door().global_position)
	for tree: Node3D in dressing.trees:
		var crown_radius: float = 0.51 * (tree.get_node("Model") as Node3D).scale.x
		for spot: Vector3 in clear_spots:
			var flat_distance: float = Vector2(tree.global_position.x - spot.x, tree.global_position.z - spot.z).length()
			assert_gt(flat_distance, crown_radius + 1.5, "%s : la couronne laisse libre le point (%s)" % [tree.name, spot])


func _buildings(node: Node) -> Array[Building]:
	var found: Array[Building] = []
	for child: Node in node.get_children():
		if child is Building:
			found.append(child as Building)
		else:
			found.append_array(_buildings(child))
	return found


func _radius_by_height_tenth(mesh: MeshInstance3D) -> Dictionary:
	var faces: PackedVector3Array = mesh.mesh.get_faces()
	var height: float = mesh.get_aabb().end.y
	var radii: Dictionary = {}
	for tenth: int in 10:
		radii[tenth] = 0.0
	for point: Vector3 in faces:
		var tenth: int = clampi(int(point.y / height * 10.0), 0, 9)
		radii[tenth] = maxf(float(radii[tenth]), maxf(absf(point.x), absf(point.z)))
	return radii


func _widest(radius_by_height: Dictionary) -> float:
	var widest: float = 0.0
	for radius: float in radius_by_height.values():
		widest = maxf(widest, radius)
	return widest


func test_foliage_moves_with_time() -> void:
	var sway: FoliageSway = dressing.sways[0]
	var mat: ShaderMaterial = sway.materials[0]
	var before: float = float(mat.get_shader_parameter(&"sway_time"))
	sway.advance(1.0)
	assert_gt(float(mat.get_shader_parameter(&"sway_time")), before)


func test_villager_birds_and_light_are_on_the_square() -> void:
	assert_not_null(dressing.villager, "un villageois")
	assert_not_null(dressing.flock, "des oiseaux")
	assert_gt(dressing.flock.birds.size(), 0, "les oiseaux sont là")
	assert_not_null(dressing.light, "une lumière qui bouge")
	assert_eq(dressing.light.sun, world.get_node("Sun"), "elle bouge le soleil de la place")


func test_villager_walks() -> void:
	var start: float = dressing.villager.offset
	dressing.villager.step(2.0)
	assert_ne(dressing.villager.offset, start, "le villageois avance")


func test_life_never_blocks_the_postman() -> void:
	for node: Node in [dressing.villager, dressing.flock, dressing.light]:
		assert_false(node is CollisionObject3D, "%s n'a aucun corps" % node.name)
	var bodies: Array[Node] = []
	for tree: Node3D in dressing.trees:
		bodies.append_array(tree.find_children("*", "CollisionObject3D", true, false))
	assert_eq(bodies.size(), 0, "un arbre n'a aucun corps")
