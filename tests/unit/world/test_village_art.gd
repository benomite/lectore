extends GutTest
## #51 : le village de test est une aquarelle, pas des formes de remplissage. Le facteur est un
## personnage qui se tourne dans le sens de la marche, la poste et les trois maisons se distinguent,
## la boîte aux lettres et le colis sont peints, et aucun aplat de couleur ne reste à l'écran.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const HOUSES: Array[String] = ["HouseA", "HouseB", "HouseC"]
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
	# La vie de la place (oiseaux, ombres de nuages) a ses propres pièces, pas des aplats de remplissage.
	if node.name in [&"Flock", &"Light", &"Villager"]:
		return
	var mesh: MeshInstance3D = node as MeshInstance3D
	if mesh != null and mesh.visible and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		out.append(mesh)
	for child: Node in node.get_children():
		_visible_meshes(child, out)


func test_post_office_and_three_houses_are_kit_houses_that_each_look_different() -> void:
	var buildings: Array[KitHouse] = [world.get_node("PostOffice") as KitHouse]
	for house: String in HOUSES:
		buildings.append(world.get_node("Houses/" + house) as KitHouse)
	for building: KitHouse in buildings:
		assert_not_null(building, "chaque bâtiment est assemblé avec le kit")
	for i: int in buildings.size():
		assert_gt(KitModel.meshes(buildings[i].get_node("Model")).size(), 10, "%s est fait de modules" % buildings[i].name)
		for j: int in range(i + 1, buildings.size()):
			var a: KitHouse = buildings[i]
			var b: KitHouse = buildings[j]
			assert_ne(a.roof_color, b.roof_color, "%s et %s : pas le même toit" % [a.name, b.name])
			assert_ne([a.width, a.depth, a.floors, a.roof_model], [b.width, b.depth, b.floors, b.roof_model], "%s et %s : pas la même forme" % [a.name, b.name])
	var walls: Array[int] = []
	for house: String in HOUSES:
		walls.append((world.get_node("Houses/" + house) as KitHouse).wall)
	walls.sort()
	assert_eq(walls, [KitHouse.Wall.STONE, KitHouse.Wall.WOOD, KitHouse.Wall.PLASTER], "trois matériaux de mur pour trois maisons")


func test_post_office_is_the_biggest_and_most_recognisable_building() -> void:
	var office: KitHouse = world.get_node("PostOffice") as KitHouse
	for house: String in HOUSES:
		var other: KitHouse = world.get_node("Houses/" + house) as KitHouse
		assert_gt(office.width * office.depth, other.width * other.depth, "la poste est plus large que %s" % house)
		assert_ne(office.roof_color, other.roof_color, "la poste a sa couleur")
	assert_not_null(office.get_node_or_null("Banner"), "une bannière rouge la signale")
	assert_true(office.get_node("Postbox") is PaintedSprite and office.get_node("Parcel") is PaintedSprite, "elle garde sa boîte et son colis")


func test_no_flat_colored_placeholder_is_drawn() -> void:
	var meshes: Array[MeshInstance3D] = []
	_visible_meshes(world, meshes)
	assert_gt(meshes.size(), 6,"le village montre des choses")
	for mesh: MeshInstance3D in meshes:
		if mesh.name == &"Ground":
			continue
		var material: Material = mesh.get_surface_override_material(0) if mesh.mesh.get_surface_count() > 0 else null
		if material == null:
			material = mesh.mesh.surface_get_material(0)
		if KitModel.is_part_of_kit_model(mesh):
			# Un modèle du kit Kenney (#224) porte le matériau du kit (sa texture, ou la couleur de l'eau de la
			# fontaine), ou celui du vent qui reprend la texture : ni aplat posé par le code, ni face peinte.
			var kit_material: Material = mesh.material_override if mesh.material_override != null else material
			assert_true(kit_material is StandardMaterial3D or kit_material is ShaderMaterial, "%s : un modèle du kit garde son matériau" % mesh.get_path())
			continue
		assert_true(material is ShaderMaterial, "%s est une aquarelle découpée, pas un aplat" % mesh.get_path())
		if material is ShaderMaterial:
			assert_not_null((material as ShaderMaterial).get_shader_parameter(&"painting"), "%s a sa peinture" % mesh.name)
	# #175 : les volumes des bâtiments sont dessinés en faces peintes (et portent toujours les ombres).
	var buildings: Array[Node] = [world.get_node("PostOffice")]
	buildings.append_array(world.get_node("Houses").get_children())
	for building: Node in buildings:
		if building is KitHouse:
			continue # #225 : une maison du kit est faite de modules, pas de volumes peints
		for volume: String in ["Walls", "Roof"]:
			var part: MeshInstance3D = building.get_node(volume) as MeshInstance3D
			assert_eq(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "%s/%s est dessiné" % [building.name, volume])
			assert_true(part.get_surface_override_material(0) is ShaderMaterial, "%s/%s est en face peinte" % [building.name, volume])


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
	assert_eq(postman.get_node("Model").get_child_count(), 1, "plus de pion : un seul dessin")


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
