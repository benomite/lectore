extends GutTest
## #158 : la livraison chez Mme Farine se joue au comptoir de sa boulangerie, sans un mot dans le décor.

var place: PlaceSet


func before_each() -> void:
	place = PlaceSets.scene_for("HouseA").instantiate() as PlaceSet
	add_child_autofree(place)


func test_house_a_is_the_real_bakery_not_the_placeholder() -> void:
	assert_true(place is BakerySet, "HouseA joue dans le décor de la boulangerie")
	assert_false(place.placeholder, "le décor provisoire est remplacé")
	assert_eq(place.scene_file_path, "res://scenes/places/bakery.tscn")
	assert_eq(str(JSON.parse_string(FileAccess.get_file_as_string("res://data/characters/mme_farine.json"))["place"]), "HouseA")


func test_a_bakery_is_recognised_without_text_bread_sacks_oven_and_flour() -> void:
	var bakery: BakerySet = place as BakerySet
	assert_gte(bakery.breads().size(), 8, "du pain sur le comptoir et les étagères")
	assert_not_null(place.get_node_or_null("Counter"), "un comptoir")
	assert_not_null(place.get_node_or_null("Oven"), "un four")
	assert_not_null(place.get_node_or_null("Oven/Fire"), "une bouche de four qui rougeoie")
	var sacks: Node = place.get_node_or_null("FlourSacks")
	assert_not_null(sacks, "des sacs de farine")
	assert_gte(sacks.find_children("Sack?", "MeshInstance3D", false, false).size(), 3, "au moins trois sacs")
	var dust: CPUParticles3D = bakery.flour_dust()
	assert_not_null(dust, "de la poussière de farine")
	assert_true(dust.emitting, "elle flotte dans l'air")


func test_floor_is_wooden_boards_not_the_squares_cobbles() -> void:
	var boards: ShaderMaterial = place.get_node("Floor").material_override as ShaderMaterial
	assert_eq(boards.get_shader_parameter(&"painting"), PlaceSet.PLANKS, "le sol est un parquet")
	for node: Node in place.find_children("*", "MeshInstance3D", true, false):
		var material: ShaderMaterial = (node as MeshInstance3D).material_override as ShaderMaterial
		if material != null:
			assert_ne(material.get_shader_parameter(&"painting"), load("res://assets/art/faces/ground_cobbles_v1.png"), "%s sans pavés" % node.name)


func test_wall_is_a_calm_cream_plaster_not_blotchy_pink() -> void:
	var plaster: ShaderMaterial = place.get_node("Wall").material_override as ShaderMaterial
	assert_gte(float(plaster.get_shader_parameter(&"wash")), 0.5, "l'enduit est lavé vers la crème")


func test_no_text_is_drawn_in_the_set() -> void:
	# Invariant n°4 : jamais de lettre dans le décor ; tout texte vient du moteur.
	assert_eq(place.find_children("*", "Label3D", true, false).size(), 0)
	assert_eq(place.find_children("*", "Label", true, false).size(), 0)


func test_mme_farine_is_not_a_coloured_shape_in_the_set() -> void:
	# #260 : elle est peinte sur sa carte, à côté de l'exercice ; le décor ne la bâtit plus en volumes.
	assert_null(place.get_node_or_null("InhabitantFigure"))


func test_bread_sacks_and_oven_are_on_screen_and_outside_the_exercise_frame() -> void:
	# Une vraie caméra posée sur `shot()`, dans un écran 16:9 : chaque pièce du décor qui dit « boulangerie »
	# se projette à l'écran, et jamais sous le cadre de l'exercice.
	var screen := SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	add_child_autofree(screen)
	var camera := Camera3D.new()
	screen.add_child(camera)
	camera.global_transform = place.shot()
	camera.fov = place.fov
	var frame: Rect2 = place.exercise_frame
	var tracked: Array[Node] = []
	tracked.append_array((place as BakerySet).breads())
	for group: String in ["Counter", "FlourSacks", "Oven", "Shelf0", "Shelf1"]:
		var root: Node = place.get_node_or_null(group)
		assert_not_null(root, "%s est dans le décor" % group)
		if root != null:
			tracked.append(root)
	var checked: int = 0
	for root: Node in tracked:
		var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
		if root is MeshInstance3D:
			meshes.append(root)
		for node: Node in meshes:
			var mesh: MeshInstance3D = node as MeshInstance3D
			var box: AABB = mesh.get_aabb()
			for corner: int in 8:
				var world: Vector3 = mesh.global_transform * box.get_endpoint(corner)
				assert_false(camera.is_position_behind(world), "%s est devant la caméra" % mesh.get_path())
				var at: Vector2 = camera.unproject_position(world) / Vector2(screen.size)
				assert_between(at.x, 0.0, 1.0, "%s tient dans l'écran" % mesh.get_path())
				assert_between(at.y, 0.0, 1.0, "%s tient dans l'écran" % mesh.get_path())
				assert_lt(at.x, frame.position.x, "%s reste à gauche du cadre de l'exercice" % mesh.get_path())
				checked += 1
	assert_gt(checked, 0)
	assert_lte(frame.end.x, 1.0)
	assert_lte(frame.end.y, 1.0)
	assert_gte(frame.size.x * 1920.0, 1000.0, "l'exercice garde au moins 1000 px de large")
