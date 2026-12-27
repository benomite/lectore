extends GutTest
## #223 : une maison assemblée avec les modules du kit Fantasy Town garde le contrat de `Building`
## (`door()` devant la vraie porte, collision sur l'empreinte) et montre murs, porte, fenêtres à volets et toit.

const HOUSE: PackedScene = preload("res://scenes/world/kit_house.tscn")
const PREVIEW: PackedScene = preload("res://scenes/world/kit_house_preview.tscn")


func _house(width: int, depth: int, floors: int, door_column: int, wall: KitHouse.Wall = KitHouse.Wall.PLASTER) -> KitHouse:
	var house: KitHouse = HOUSE.instantiate() as KitHouse
	house.width = width
	house.depth = depth
	house.floors = floors
	house.door_column = door_column
	house.wall = wall
	add_child_autofree(house)
	return house


func _names(house: KitHouse) -> Array[String]:
	var out: Array[String] = []
	for child: Node in house.get_node("Model").get_children():
		out.append(String(child.get_meta(&"kit", "")))
	return out


## Le premier module du kit de ce nom (Godot renomme les doublons, la méta `kit` garde le modèle).
func _first(house: KitHouse, model: String) -> Node3D:
	for child: Node in house.get_node("Model").get_children():
		if child.get_meta(&"kit", "") == model:
			return child as Node3D
	return null


func test_a_kit_house_is_a_building_with_a_door_marker() -> void:
	var house: KitHouse = _house(3, 2, 2, 1)
	assert_true(house is Building, "les livraisons trouvent les maisons par `is Building`")
	assert_not_null(house.door())
	assert_true(house.door() is Marker3D)


func test_the_door_stands_in_front_of_the_door_opening() -> void:
	for column: int in 3:
		var house: KitHouse = _house(3, 2, 2, column)
		var opening: Node3D = house.door_opening()
		assert_not_null(opening, "la façade a un module « porte »")
		assert_eq(opening.get_meta(&"kit"), "wall-door")
		var gap: Vector3 = house.door().position - opening.position
		assert_almost_eq(gap.x, 0.0, 0.01, "dans l'axe de la porte (colonne %d)" % column)
		assert_gt(house.door().position.z, 0.5, "devant la façade (z = 0), côté +z")
		assert_gt(gap.z, 0.0, "devant l'ouverture, pas derrière")
		assert_lt(gap.z, 2.0, "et pas loin")
		assert_almost_eq(house.door().position.y, 0.0, 0.01, "au sol")


func test_the_wood_house_uses_the_wood_door() -> void:
	var house: KitHouse = _house(3, 2, 1, 0, KitHouse.Wall.WOOD)
	assert_eq(house.door_opening().get_meta(&"kit"), "wall-wood-door")


func test_the_collision_covers_the_footprint() -> void:
	for size: Vector3i in [Vector3i(3, 2, 1), Vector3i(5, 3, 2), Vector3i(2, 2, 3)]:
		var house: KitHouse = _house(size.x, size.y, size.z, 0)
		var shape_node: CollisionShape3D = house.get_node("Shape") as CollisionShape3D
		var box: BoxShape3D = shape_node.shape as BoxShape3D
		assert_not_null(box)
		assert_gte(box.size.x, size.x, "toute la largeur")
		assert_gte(box.size.z, size.y, "toute la profondeur")
		assert_gte(box.size.y, size.z, "au moins les étages")
		# La boîte va de z = 0 (façade) à z = -profondeur.
		assert_almost_eq(shape_node.position.z + box.size.z * 0.5, 0.0, 0.01)
		assert_almost_eq(shape_node.position.z - box.size.z * 0.5, -size.y, 0.01)
		assert_almost_eq(shape_node.position.x, 0.0, 0.01)


func test_every_wall_cell_has_depth_and_windows_have_shutters() -> void:
	var house: KitHouse = _house(3, 2, 2, 1, KitHouse.Wall.STONE)
	var names: Array[String] = _names(house)
	assert_eq(names.count("wall-door"), 1, "une porte")
	assert_gt(names.count("wall-window-shutters"), 3, "des fenêtres à volets")
	# 2 étages × (3 + 3 + 2 + 2) cellules de mur, plus 6 modules de toit, plus 2 pignons.
	var walls: int = names.count("wall-door") + names.count("wall-window-shutters") + names.count("wall")
	assert_eq(walls, 2 * (3 + 3 + 2 + 2), "un mur par cellule de façade, d'étage et de face")
	for child: Node in house.get_node("Model").get_children():
		if String(child.get_meta(&"kit", "")).begins_with("wall"):
			assert_true(_has_mesh(child), "%s est un vrai modèle du kit" % child.name)


func test_the_roof_has_two_slopes_with_eaves_and_the_chimney_is_optional() -> void:
	var without: KitHouse = _house(3, 2, 1, 1)
	assert_eq(_names(without).count("roof"), 6, "deux versants par colonne")
	assert_false(_names(without).has("chimney"))
	var roof_front: Node3D = _first(without, "roof")
	# Le bas du versant avant (x local -0,567) tombe à z = position.z + 0,567 × échelle : au-delà de la façade (z = 0).
	assert_gt(roof_front.position.z + 0.567 * roof_front.scale.x, 0.0, "l'avant-toit dépasse la façade")
	var with_chimney: KitHouse = _house(3, 2, 1, 1)
	with_chimney.chimney = true
	assert_true(_names(with_chimney).has("chimney"), "la cheminée demandée est là")


func test_the_balcony_replaces_the_window_above_the_door() -> void:
	var house: KitHouse = _house(3, 2, 2, 1)
	house.balcony = true
	assert_true(_names(house).has("balcony-wall-fence"))
	var plain: KitHouse = _house(3, 2, 2, 1)
	assert_false(_names(plain).has("balcony-wall-fence"))


func test_materials_are_applied_in_one_place() -> void:
	var node: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = StandardMaterial3D.new()
	node.mesh = mesh
	add_child_autofree(node)
	KitHouse.apply_material(node, Color(1.0, 0.5, 0.5), KitPainter.ROOF)
	var override: ShaderMaterial = node.get_surface_override_material(0) as ShaderMaterial
	assert_not_null(override, "l'aquarelle passe par apply_material")
	assert_eq(override.shader, KitPainter.SHADER, "c'est l'aquarelle du kit, pas la palette plate")
	assert_almost_eq((override.get_shader_parameter(&"tint") as Color).g, 0.5, 0.001, "la teinte multiplie la peinture")
	assert_eq((mesh.material as StandardMaterial3D).albedo_color, Color.WHITE, "le matériau du kit n'est pas modifié")


func test_every_module_and_gable_of_a_house_is_watercolor() -> void:
	var house: KitHouse = _house(4, 3, 2, 2)
	house.chimney = true
	var count: int = 0
	for mesh: MeshInstance3D in KitModel.meshes(house.get_node("Model")):
		count += 1
		assert_true(KitModel.is_watercolor(mesh), "%s : peint à l'aquarelle" % mesh.get_path())
	assert_gt(count, 20, "murs, toit, pignons et cheminée")


func test_the_preview_shows_at_least_five_different_variants() -> void:
	var preview: Node3D = PREVIEW.instantiate() as Node3D
	add_child_autofree(preview)
	await wait_frames(2)
	assert_gte(preview.houses.size(), 5)
	var looks: Dictionary = {}
	for house: KitHouse in preview.houses:
		looks["%d-%d-%d-%d-%s-%s-%s" % [house.width, house.depth, house.floors, house.wall, house.roof_model, house.roof_color, house.chimney]] = true
		assert_not_null(house.door_opening(), "%s a sa porte" % house.name)
	assert_gte(looks.size(), 5, "des maisons visiblement différentes")
	assert_true(preview.camera.current)


func _has_mesh(node: Node) -> bool:
	if node is MeshInstance3D:
		return true
	for child: Node in node.get_children():
		if _has_mesh(child):
			return true
	return false
