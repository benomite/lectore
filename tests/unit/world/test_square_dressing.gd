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
	world = root.get_node("WorldView/World/TestVillageWorld") as Node3D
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
		assert_true((building as Building).painted_volume, "%s est peint" % building.name)
		assert_true(_painted(building.get_node("Walls") as MeshInstance3D), "%s : murs" % building.name)
		assert_true(_painted(building.get_node("Roof") as MeshInstance3D), "%s : toit" % building.name)


func test_trees_are_painted_and_sway_without_losing_their_painting() -> void:
	assert_gt(dressing.trees.size(), 2, "des arbres sur la place")
	for tree: Node3D in dressing.trees:
		assert_true(_painted(tree.get_node("Trunk") as MeshInstance3D), "tronc peint")
		for i: int in 3:
			var blob: MeshInstance3D = tree.get_node("Foliage%d" % i) as MeshInstance3D
			assert_true(_painted(blob), "feuillage peint, le vent ne remplace pas la peinture")
			assert_null(blob.material_override, "pas de matériau de vent plat par-dessus")
			var mat: ShaderMaterial = blob.get_surface_override_material(0) as ShaderMaterial
			assert_gt(float(mat.get_shader_parameter(&"strength")), 0.0, "le vent souffle sur le feuillage")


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
