extends GutTest
## #305 : chaque rue et chaque lieu du village a un panneau net à lire, dit à voix haute par le bouton de
## lecture ; à chaque carrefour, des panneaux en mots et flèche mènent aux lieux ; les noms sont courts.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const MAX_SYLLABLES_PER_WORD: int = 2

var round_scene: RoundScene
var data: Dictionary = {}


func before_each() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
	data = {"streets": lines["signs"]["streets"], "places": lines["places"]}
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.speaker = func(_text: String) -> void: pass
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func _sign_named(sign_name: String) -> WorldText:
	for sign_text: WorldText in round_scene.signs().signs():
		if sign_text.name == sign_name:
			return sign_text
	return null


func _label_of(text: String) -> WordLabel:
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if (node as WordLabel).text == text:
			return node as WordLabel
	return null


func test_every_street_has_a_sign_with_its_name() -> void:
	for street_id: String in data["streets"]:
		var sign_text: WorldText = _sign_named("Street_%s" % street_id)
		assert_not_null(sign_text, "un panneau pour la rue %s" % street_id)
		assert_eq(sign_text.text, data["streets"][street_id])


func test_every_place_has_a_sign_with_its_name() -> void:
	for building: String in ["PostOffice", "HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]:
		var sign_text: WorldText = _sign_named("Place_%s" % building)
		assert_not_null(sign_text, "un panneau pour %s" % building)
		assert_eq(sign_text.text, data["places"][building])
	assert_not_null(_sign_named("Arrow_pond_0"), "l'étang se lit sur le panneau de son carrefour")
	assert_true(_sign_named("Arrow_pond_0").text.ends_with(data["places"]["Pond"]))


func test_the_place_signs_stand_over_their_door() -> void:
	for building: String in ["PostOffice", "HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]:
		var door: Vector3 = round_scene.door_of(building)
		var sign_text: WorldText = _sign_named("Place_%s" % building)
		assert_almost_eq(sign_text.global_position.x, door.x, 1.2, "le panneau de %s est au-dessus de sa porte" % building)


func test_every_crossing_points_to_places_with_word_and_arrow() -> void:
	for crossing: Dictionary in VillageSigns.CROSSINGS:
		var street_id: String = str(crossing["street"])
		for i: int in crossing["arrows"].size():
			var place_name: String = data["places"][crossing["arrows"][i][0]]
			var expected: String = "%s %s" % [VillageSigns.LEFT_ARROW, place_name] if crossing["arrows"][i][1] == VillageSigns.LEFT else "%s %s" % [place_name, VillageSigns.RIGHT_ARROW]
			assert_eq(_sign_named("Arrow_%s_%d" % [street_id, i]).text, expected)


func test_every_arrow_points_toward_its_place() -> void:
	for crossing: Dictionary in VillageSigns.CROSSINGS:
		for arrow: Array in crossing["arrows"]:
			var direction: float = signf(_place_x(str(arrow[0])) - float(crossing["x"]))
			assert_eq(direction, float(arrow[1]), "à %s, la flèche vers %s montre le bon côté" % [crossing["street"], arrow[0]])


func test_every_place_is_pointed_to_by_a_crossing() -> void:
	var pointed: Array[String] = []
	for crossing: Dictionary in VillageSigns.CROSSINGS:
		for arrow: Array in crossing["arrows"]:
			pointed.append(str(arrow[0]))
	for place_id: String in data["places"]:
		assert_true(pointed.has(place_id), "un carrefour mène à %s" % place_id)


func _place_x(place_id: String) -> float:
	if VillageSigns.PLACE_X.has(place_id):
		return float(VillageSigns.PLACE_X[place_id])
	return round_scene.get_node("Village/WorldView/World/PostOfficeSquare/" + place_id).global_position.x


func test_the_read_button_says_the_name_without_the_arrow() -> void:
	round_scene.signs().update_near(round_scene.signs().signs()[0].global_position)
	await wait_physics_frames(2)
	for sign_text: WorldText in round_scene.signs().signs():
		sign_text.visible = true
	await wait_process_frames(2)
	var arrow: WordLabel = _label_of("%s %s" % [VillageSigns.LEFT_ARROW, data["places"]["PostOffice"]])
	assert_not_null(arrow)
	assert_eq(arrow.read_text(), data["places"]["PostOffice"])
	var street: WordLabel = _label_of(data["streets"]["bakery"])
	assert_eq(street.read_text(), data["streets"]["bakery"])


func test_a_sign_shows_only_near_the_postman() -> void:
	var signs: VillageSigns = round_scene.signs()
	signs.update_near(Vector3(-8.5, 0.0, 2.0))
	assert_true(_sign_named("Street_bakery").visible)
	assert_false(_sign_named("Street_pond").visible)


func test_door_arrow_and_map_say_the_same_name() -> void:
	var map: VillageMap = round_scene.village_map()
	for place_id: String in VillageSigns.PLACE_X:
		assert_eq(_sign_named("Place_%s" % place_id).text, data["places"][place_id])
		assert_eq(map.names[place_id], data["places"][place_id])
	for crossing: Dictionary in VillageSigns.CROSSINGS:
		for i: int in crossing["arrows"].size():
			var name_text: String = _sign_named("Arrow_%s_%d" % [crossing["street"], i]).spoken_text
			assert_eq(name_text, data["places"][crossing["arrows"][i][0]])


func test_the_voice_pipeline_says_every_sign() -> void:
	var spoken: Array[String] = []
	for line: String in RoundTexts.round_texts({"words": []}):
		spoken.append(Speech.normalize(line))
	for name_text: String in data["streets"].values() + data["places"].values():
		assert_true(spoken.has(Speech.normalize(name_text)), "« %s » a sa voix" % name_text)


func test_the_names_are_short_words_a_child_can_read() -> void:
	for name_text: String in data["streets"].values() + data["places"].values():
		for word: String in name_text.replace("'", " ").split(" ", false):
			assert_lte(Syllabifier.split(word).size(), MAX_SYLLABLES_PER_WORD, "« %s » : un mot de %d syllabes au plus" % [word, MAX_SYLLABLES_PER_WORD])
