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


func test_no_text_is_drawn_in_the_set() -> void:
	# Invariant n°4 : jamais de lettre dans le décor ; tout texte vient du moteur.
	assert_eq(place.find_children("*", "Label3D", true, false).size(), 0)
	assert_eq(place.find_children("*", "Label", true, false).size(), 0)


func test_mme_farine_stands_in_the_set_at_the_inhabitant_spot() -> void:
	var baker: Node3D = place.get_node_or_null("InhabitantFigure") as Node3D
	assert_not_null(baker, "Mme Farine est dans le décor")
	assert_eq(baker.position, (place.get_node("InhabitantSpot") as Marker3D).position)
	assert_not_null(baker.get_node_or_null("Toque"), "sa toque de boulangère")


func test_the_exercise_frame_leaves_the_counter_visible_and_stays_on_screen() -> void:
	var frame: Rect2 = place.exercise_frame
	assert_gte(frame.position.x, 0.3, "le décor reste visible à gauche de l'exercice")
	assert_lte(frame.end.x, 1.0)
	assert_lte(frame.end.y, 1.0)
