extends GutTest
## #51 : le village de test est une aquarelle, pas des formes de remplissage. Le facteur est un
## personnage qui se tourne dans le sens de la marche, la poste et les trois maisons se distinguent,
## la boîte aux lettres et le colis sont peints, et aucun aplat de couleur ne reste à l'écran.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const HOUSES: Array[String] = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
## Caméra du village : vue de face, légèrement plongeante.
const VIEW: Basis = Basis.IDENTITY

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
	assert_true(office.get_node("Postbox") is PaintedSprite and office.get_node("Parcel") is PaintedSprite, "elle garde sa boîte et son colis")


func test_no_flat_colored_placeholder_is_drawn() -> void:
	var meshes: Array[MeshInstance3D] = []
	_visible_meshes(world, meshes)
	assert_gt(meshes.size(), 6,"le village montre des choses")
	for mesh: MeshInstance3D in meshes:
		if mesh.name in [&"Ground", &"InkLines"]:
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


func test_mailbox_and_parcel_are_painted_props() -> void:
	for prop_name: String in ["Postbox", "Parcel"]:
		var prop: PaintedSprite = world.get_node("PostOffice/" + prop_name) as PaintedSprite
		assert_not_null(prop, prop_name)
		assert_eq(prop.painting.resource_path, "res://assets/art/objets/boite_aux_lettres_colis_v1.png")
	var box: PaintedSprite = world.get_node("PostOffice/Postbox") as PaintedSprite
	var parcel: PaintedSprite = world.get_node("PostOffice/Parcel") as PaintedSprite
	assert_lt(box.region.end.x, parcel.region.position.x + 0.02, "la boîte et le colis sont deux morceaux distincts de la feuille")


func test_postman_is_the_painted_character_sheet() -> void:
	var sprite: PaintedSprite = postman.get_node("Model/Sprite") as PaintedSprite
	assert_eq(sprite.painting.resource_path, "res://assets/art/perso/facteur_turnaround_v1.png")
	assert_eq(postman.get_node("Model").get_children().filter(func(node: Node) -> bool: return node is MeshInstance3D).size(), 1, "plus de pion : un seul dessin")
	assert_false(postman.bike().visible, "le vélo n'est là qu'une fois donné")


func test_facing_view_picks_front_back_and_side() -> void:
	assert_eq(Postman.facing_view(Vector3(0, 0, 1), VIEW)["view"], &"front", "vers l'écran : de face")
	assert_eq(Postman.facing_view(Vector3(0, 0, -1), VIEW)["view"], &"back", "vers le fond : de dos")
	var right: Dictionary = Postman.facing_view(Vector3(1, 0, 0.2), VIEW)
	assert_eq(right["view"], &"side")
	assert_false(right["mirrored"], "la feuille montre le profil allant à droite")
	var left: Dictionary = Postman.facing_view(Vector3(-1, 0, -0.2), VIEW)
	assert_eq(left["view"], &"side")
	assert_true(left["mirrored"], "à gauche : le profil est retourné")


func test_postman_turns_to_face_where_he_walks() -> void:
	var sprite: PaintedSprite = postman.get_node("Model/Sprite") as PaintedSprite
	postman.controlled = false
	postman.walk_direction = Vector3(0, 0, -1)
	await wait_physics_frames(2)
	assert_eq(postman.view, &"back")
	assert_eq(sprite.region, Postman.SHEET_VIEWS[&"back"], "il marche vers le fond : on voit son dos")
	postman.walk_direction = Vector3(-1, 0, 0)
	await wait_physics_frames(2)
	assert_eq(postman.view, &"side")
	assert_true(sprite.flip_h, "vers la gauche : profil retourné")
	assert_eq(sprite.region, Postman.SHEET_VIEWS[&"side"])
	postman.walk_direction = Vector3(0, 0, 1)
	await wait_physics_frames(2)
	assert_eq(sprite.region, Postman.SHEET_VIEWS[&"front"], "vers l'écran : de face")
	assert_false(sprite.flip_h)
	# À l'arrêt, il garde la vue d'avant.
	postman.walk_direction = Vector3.ZERO
	await wait_physics_frames(2)
	assert_eq(sprite.region, Postman.SHEET_VIEWS[&"front"])
