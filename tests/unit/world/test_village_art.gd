extends GutTest
## #51 : le village de test est une aquarelle, pas des formes de remplissage. Le facteur est un
## personnage qui se tourne dans le sens de la marche, la poste et les trois maisons se distinguent,
## la boîte aux lettres et le colis sont peints, et aucun aplat de couleur ne reste à l'écran.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const HOUSES: Array[String] = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]

var root: Control
var world: Node3D
var postman: Postman


func before_each() -> void:
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)


func _visible_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	# La vie de la place (oiseaux, fumée, drapeau, linge, canards, cloche, ombres de nuages) a ses propres pièces, pas des aplats de remplissage.
	if node.name in [&"Flock", &"Life", &"Light", &"Villager"]:
		return
	var mesh: MeshInstance3D = node as MeshInstance3D
	if mesh != null and mesh.visible and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		out.append(mesh)
	for child: Node in node.get_children():
		_visible_meshes(child, out)


func test_post_office_and_three_houses_are_each_their_own_model() -> void:
	var models: Dictionary = {}
	var buildings: Array[Node] = [world.get_node("PostOffice")]
	buildings.append_array(world.get_node("Houses").get_children())
	for building: Node in buildings:
		assert_true(building is HeroBuilding, "%s est un bâtiment vedette" % building.name)
		models[(building as HeroBuilding).model.resource_path] = true
	assert_eq(models.size(), 7, "sept bâtiments, sept modèles")


func test_post_office_is_the_tallest_building_and_keeps_its_props() -> void:
	var office: HeroBuilding = world.get_node("PostOffice") as HeroBuilding
	for house: String in HOUSES:
		assert_gt(office.height, (world.get_node("Houses/" + house) as HeroBuilding).height, "la poste domine %s" % house)
	assert_true(office.get_node("Postbox") is PaintedModel and office.get_node("Parcel") is PaintedModel, "elle garde sa boîte et son colis")


const PAINTED_BY_THEIR_SHADER: Array[StringName] = [&"Ground", &"InkLines", &"PigmentLayer", &"River", &"PondWater", &"Paper"]


func test_no_flat_colored_placeholder_is_drawn() -> void:
	var meshes: Array[MeshInstance3D] = []
	_visible_meshes(world, meshes)
	assert_gt(meshes.size(), 6,"le village montre des choses")
	for mesh: MeshInstance3D in meshes:
		if mesh.name in PAINTED_BY_THEIR_SHADER:
			continue
		var material: Material = mesh.get_surface_override_material(0) if mesh.mesh.get_surface_count() > 0 else null
		if material == null:
			material = mesh.mesh.surface_get_material(0)
		if mesh.material_override != null:
			material = mesh.material_override
		if KitModel.is_part_of_kit_model(mesh):
			# Un modèle du kit Kenney est peint à l'aquarelle du kit (#222, #227) : ni palette plate du kit, ni
			# aplat posé par le code.
			assert_true(KitModel.is_watercolor(mesh), "%s : un modèle du kit est peint à l'aquarelle" % mesh.get_path())
			continue
		if material is StandardMaterial3D and (material as StandardMaterial3D).albedo_texture != null:
			continue
		assert_true(material is ShaderMaterial, "%s est une aquarelle découpée, pas un aplat" % mesh.get_path())
		if material is ShaderMaterial:
			assert_not_null((material as ShaderMaterial).get_shader_parameter(&"painting"), "%s a sa peinture" % mesh.name)


func test_the_mailbox_and_the_parcel_have_a_real_depth() -> void:
	for prop_name: String in ["Postbox", "Parcel"]:
		var prop: PaintedModel = world.get_node("PostOffice/" + prop_name) as PaintedModel
		var bounds: AABB = HeroBuilding.mesh_bounds(prop.figure)
		assert_gt(minf(bounds.size.x, bounds.size.z), bounds.size.y * 0.25, "%s se regarde de tous les côtés" % prop_name)


func test_no_flat_picture_stands_in_the_village() -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.name in PAINTED_BY_THEIR_SHADER or not mesh.mesh is QuadMesh:
			continue
		var material: ShaderMaterial = mesh.mesh.surface_get_material(0) as ShaderMaterial
		assert_false(material != null and material.shader == PaintedGroup.CARD_SHADER, "%s est une image plate" % mesh.get_path())


func test_the_postman_is_a_painted_character_with_a_real_depth() -> void:
	var bounds: AABB = HeroBuilding.mesh_bounds(postman.character().figure)
	assert_gt(bounds.size.z, bounds.size.y * 0.15, "un vrai corps, pas une découpe")
	assert_false(postman.bike().visible, "le vélo n'est là qu'une fois donné")


func test_the_postman_walks_then_runs_when_he_insists_and_breathes_when_he_waits() -> void:
	assert_eq(postman.character().pose, &"stand")
	postman.controlled = false
	postman.walk_direction = Vector3.RIGHT
	await wait_physics_frames(6)
	assert_eq(postman.character().pose, &"walk")
	await wait_physics_frames(60)
	assert_eq(postman.character().pose, &"run")
	postman.on_bike = true
	assert_eq(postman.character().pose, &"sit", "assis sur la selle")


func test_the_postman_turns_to_face_where_he_walks_and_keeps_looking_there() -> void:
	postman.controlled = false
	for direction: Vector3 in [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]:
		postman.walk_direction = direction
		await wait_process_frames(60)
		assert_gt(postman.character().global_basis.z.normalized().dot(direction), 0.95, "il regarde vers %s" % direction)
	postman.walk_direction = Vector3.ZERO
	await wait_process_frames(10)
	assert_gt(postman.character().global_basis.z.normalized().dot(Vector3.BACK), 0.95)
