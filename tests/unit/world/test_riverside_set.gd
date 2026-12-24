extends GutTest
## #160 : le décor de Zoé est un vrai décor de bord de rivière, pas le décor provisoire.

const SET: PackedScene = preload("res://scenes/places/riverside.tscn")


func _riverside() -> PlaceSet:
	var place: PlaceSet = autofree(SET.instantiate()) as PlaceSet
	add_child(place)
	return place


func test_house_b_plays_in_the_riverside_set_not_the_placeholder() -> void:
	var place: PlaceSet = _riverside()
	assert_false(place.placeholder, "plus de décor provisoire")
	assert_eq(PlaceSets.BY_BUILDING["HouseB"], "res://scenes/places/riverside.tscn")
	assert_null(place.get_node_or_null("Counter"), "ni le comptoir ni le mur du provisoire")
	assert_null(place.get_node_or_null("Wall"))


func test_the_set_has_water_reeds_an_easel_and_bright_paint_pots() -> void:
	var place: PlaceSet = _riverside()
	assert_not_null(place.get_node_or_null("Water"), "de l'eau")
	assert_not_null(place.get_node_or_null("Reed0"), "des roseaux")
	assert_not_null(place.get_node_or_null("Easel/Canvas"), "un chevalet et sa toile")
	var pots: Array[Node] = place.get_tree().get_nodes_in_group("paint_pot")
	assert_gte(pots.size(), 4, "des pots de peinture")
	# Des couleurs vives : saturées, et toutes différentes.
	var seen: Array[Color] = []
	for i: int in pots.size():
		var paint: MeshInstance3D = place.get_node("PaintTable/Paint%d" % i) as MeshInstance3D
		var color: Color = (paint.material_override as StandardMaterial3D).albedo_color
		assert_gt(color.s, 0.5, "peinture vive %d" % i)
		assert_false(seen.has(color), "chaque pot a sa couleur")
		seen.append(color)


func test_zoe_stands_in_the_set_at_the_inhabitant_spot() -> void:
	var place: PlaceSet = _riverside()
	var figure: Node3D = place.get_node_or_null("InhabitantFigure") as Node3D
	assert_not_null(figure, "Zoé est dans le décor")
	assert_eq(figure.global_position, place.inhabitant_spot())


func test_the_set_keeps_a_camera_shot_and_a_frame_that_leaves_the_scenery_visible() -> void:
	var place: PlaceSet = _riverside()
	assert_not_null(place.get_node_or_null("Shot"))
	assert_lt(place.exercise_frame.size.x, 0.7, "le décor reste visible autour de l'exercice")
	# Le chevalet et les pots sont à gauche du cadre de l'exercice : ils ne se cachent pas sous les mots.
	var easel: Node3D = place.get_node("Easel") as Node3D
	assert_lt(easel.global_position.x, place.inhabitant_spot().x)
