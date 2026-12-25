extends GutTest
## #159 : la livraison de la maison verte se joue dans le jardin de Papi Gaston : carrés de légumes,
## poulailler et poules, outils ; Gaston se tient dans le décor, hors du cadre de l'exercice.

var garden: GardenSet


func before_each() -> void:
	garden = PlaceSets.scene_for("HouseC").instantiate() as GardenSet
	add_child_autofree(garden)


func _names_starting_with(prefix: String) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in garden.get_children():
		if String(child.name).begins_with(prefix):
			found.append(child)
	return found


func test_the_green_house_has_the_real_garden_not_the_placeholder() -> void:
	assert_not_null(garden, "la maison verte donne le jardin")
	assert_false(garden.placeholder, "plus de décor provisoire")
	assert_null(garden.get_node_or_null("Counter"), "pas de comptoir de boulangerie")
	assert_null(garden.get_node_or_null("Wall"), "pas de mur : on est dehors")


func test_the_garden_has_vegetable_beds_with_vegetables_in_them() -> void:
	var beds: Array[Node] = _names_starting_with("VegetableBed")
	assert_gte(beds.size(), 3, "des carrés de légumes")
	for bed: Node in beds:
		assert_gte(bed.get_child_count(), 8, "%s a de la terre et des légumes" % bed.name)


func test_the_garden_has_a_hen_house_and_hens() -> void:
	assert_not_null(garden.get_node_or_null("HenHouse"), "un poulailler")
	var hens: Array[Node] = _names_starting_with("Hen").filter(func(n: Node) -> bool: return n.name != &"HenHouse")
	assert_gte(hens.size(), 2, "des poules")
	for hen: Node in hens:
		assert_not_null(hen.get_node_or_null("Comb"), "%s a une crête" % hen.name)
		assert_not_null(hen.get_node_or_null("Beak"), "%s a un bec" % hen.name)


func test_the_garden_has_the_old_gardeners_tools() -> void:
	for tool_name: String in ["Wheelbarrow", "Rake", "Spade", "WateringCan"]:
		assert_not_null(garden.get_node_or_null(tool_name), tool_name)
	assert_not_null(garden.get_node_or_null("Fence"), "une clôture")
	assert_not_null(garden.get_node_or_null("Hedge"), "une haie")
	assert_not_null(garden.get_node_or_null("Floor"), "un sol")


func test_gaston_stands_in_the_set_at_his_spot() -> void:
	var gaston: Node3D = garden.get_node_or_null("InhabitantFigure") as Node3D
	assert_not_null(gaston, "Gaston est dans le décor")
	assert_eq(gaston.global_position, garden.inhabitant_spot(), "à l'endroit prévu pour l'habitant")
	assert_not_null(gaston.get_node_or_null("HatBrim"), "son chapeau de paille")


func test_gaston_is_seen_beside_the_exercise_frame_not_under_it() -> void:
	var camera := Camera3D.new()
	camera.fov = garden.fov
	camera.transform = garden.shot()
	add_child_autofree(camera)
	camera.make_current()
	await wait_physics_frames(1)
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var head: Vector3 = garden.inhabitant_spot() + Vector3(0, 1.8, 0)
	var on_screen: Vector2 = camera.unproject_position(head)
	assert_gt(on_screen.x, 0.0, "Gaston est à l'écran")
	assert_lt(on_screen.x / size.x, garden.exercise_frame.position.x, "à gauche du cadre de l'exercice : l'interface ne le couvre pas")
	var house: Vector2 = camera.unproject_position(garden.get_node("HenHouse").global_position + Vector3(0, 1, 0))
	assert_lt(house.x / size.x, garden.exercise_frame.position.x, "le poulailler se voit aussi à côté du cadre")
