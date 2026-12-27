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
		# #225 : les maisons sont assemblées avec le kit (matériaux du kit, ni volume peint ni boîte de remplissage).
		assert_true(building is KitHouse, "%s est une maison du kit" % building.name)
		assert_gt(KitModel.meshes(building.get_node("Model")).size(), 10, "%s : murs et toit en modules" % building.name)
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
