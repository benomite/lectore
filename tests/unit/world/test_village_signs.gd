extends GutTest
## #305 : chaque rue et chaque lieu du village a un panneau net à lire, dit à voix haute par le bouton de
## lecture ; à chaque carrefour, des panneaux en mots et flèche mènent aux lieux ; les noms sont courts.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const MAX_SYLLABLES_PER_WORD: int = 2
const SETTLE_FRAMES: int = 300

var round_scene: RoundScene
var data: Dictionary = {}


func before_each() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
	data = {"streets": lines["signs"]["streets"], "places": lines["places"]}
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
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
	for node: Node in get_tree().get_first_node_in_group(&"world_text_layer").get_children():
		if node is WordLabel and (node as WordLabel).text == text:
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
	assert_not_null(_sign_named("Arrow_pond_1"), "l'étang se lit sur le panneau de son carrefour")
	assert_true(_sign_named("Arrow_pond_1").text.contains(data["places"]["Pond"]))


func test_the_place_signs_stand_over_their_door() -> void:
	for building: String in ["PostOffice", "HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]:
		var door: Vector3 = round_scene.door_of(building)
		var sign_text: WorldText = _sign_named("Place_%s" % building)
		var gap: Vector2 = Vector2(sign_text.global_position.x - door.x, sign_text.global_position.z - door.z)
		assert_lt(gap.length(), 2.4, "le panneau de %s est au-dessus de sa porte" % building)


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
			var direction: float = signf(_place_x(str(arrow[0])) - (crossing["at"] as Vector2).x)
			assert_eq(direction, float(arrow[1]), "à %s, la flèche vers %s montre le bon côté" % [crossing["street"], arrow[0]])


func test_every_place_is_pointed_to_by_a_crossing() -> void:
	var pointed: Array[String] = []
	for crossing: Dictionary in VillageSigns.CROSSINGS:
		for arrow: Array in crossing["arrows"]:
			pointed.append(str(arrow[0]))
	for place_id: String in data["places"]:
		assert_true(pointed.has(place_id), "un carrefour mène à %s" % place_id)


func _place_x(place_id: String) -> float:
	if VillageSigns.PLACE_IDS.has(place_id):
		return round_scene.door_of(place_id).x
	return round_scene.get_node("Village/WorldView/World/PostOfficeSquare/" + place_id).global_position.x


func test_the_read_button_says_the_name_without_the_arrow() -> void:
	round_scene.signs().update_near(round_scene.signs().signs()[0].global_position, true)
	await wait_physics_frames(2)
	for sign_text: WorldText in round_scene.signs().signs():
		sign_text.visible = true
	await wait_process_frames(2)
	var arrow: WordLabel = _label_of("%s %s" % [data["places"]["PostOffice"], VillageSigns.RIGHT_ARROW])
	assert_not_null(arrow)
	assert_eq(arrow.read_text(), data["places"]["PostOffice"])
	var street: WordLabel = _label_of(data["streets"]["bakery"])
	assert_eq(street.read_text(), data["streets"]["bakery"])


func test_a_sign_shows_only_near_the_postman() -> void:
	var signs: VillageSigns = round_scene.signs()
	signs.update_near(_sign_named("Street_bakery").global_position, true)
	assert_true(_sign_named("Street_bakery").visible)
	assert_false(_sign_named("Street_pond").visible)


func test_door_arrow_and_map_say_the_same_name() -> void:
	var map: VillageMap = round_scene.village_map()
	for place_id: String in VillageSigns.PLACE_IDS:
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


func _screen_rect(label: WordLabel) -> Rect2:
	return Rect2(label.position, label.size)


func _board_rect(board: MeshInstance3D) -> Rect2:
	var camera: Camera3D = board.get_viewport().get_camera_3d()
	var layer: Control = get_tree().get_first_node_in_group(&"world_text_layer") as Control
	var ratio: Vector2 = layer.size / Vector2(board.get_viewport().get_visible_rect().size)
	var half: Vector3 = (board.mesh as BoxMesh).size * 0.5
	var rect := Rect2()
	var first: bool = true
	for corner: Vector3 in [Vector3(-half.x, -half.y, half.z), Vector3(half.x, half.y, half.z)]:
		var point: Vector2 = camera.unproject_position(board.global_transform * corner) * ratio
		rect = Rect2(point, Vector2.ZERO) if first else rect.expand(point)
		first = false
	return rect


func _visible_labels() -> Array[WordLabel]:
	var found: Array[WordLabel] = []
	var screen: Rect2 = Rect2(Vector2.ZERO, (get_tree().get_first_node_in_group(&"world_text_layer") as Control).size)
	for sign_text: WorldText in round_scene.signs().signs():
		if sign_text.visible:
			for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
				var label: WordLabel = node as WordLabel
				if label.world_anchored and label.visible and label.text == sign_text.text and not found.has(label) and screen.intersects(_screen_rect(label)):
					found.append(label)
	return found


func _crossing_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for crossing: Dictionary in VillageSigns.CROSSINGS:
		var at: Vector2 = crossing["at"]
		spots.append(Vector3(at.x, 0.0, at.y - 1.8))
	return spots


func _walk_to(spot: Vector3) -> void:
	var postman: Node3D = round_scene.get_node("Village/WorldView/World/PostOfficeSquare/Postman")
	postman.global_position = spot
	await wait_physics_frames(SETTLE_FRAMES)
	await wait_process_frames(3)


func test_no_two_signs_overlap_at_a_crossing() -> void:
	for spot: Vector3 in _crossing_spots():
		await _walk_to(spot)
		var labels: Array[WordLabel] = _visible_labels()
		assert_gt(labels.size(), 0, "des panneaux se lisent en %s" % spot)
		for i: int in labels.size():
			for j: int in range(i + 1, labels.size()):
				assert_false(_screen_rect(labels[i]).intersects(_screen_rect(labels[j])), "en %s, « %s » et « %s » se chevauchent" % [spot, labels[i].text, labels[j].text])


func test_every_label_sits_on_its_painted_board() -> void:
	var boards: Array[MeshInstance3D] = round_scene.signs().boards()
	for spot: Vector3 in _crossing_spots():
		await _walk_to(spot)
		for label: WordLabel in _visible_labels():
			if data["places"].values().has(label.text):
				continue
			var holder: Rect2 = Rect2()
			for board: MeshInstance3D in boards:
				var rect: Rect2 = _board_rect(board)
				if rect.has_point(_screen_rect(label).get_center()):
					holder = rect
			assert_true(holder.encloses(_screen_rect(label)),"en %s, « %s » tient sur sa planche" % [spot, label.text])


func test_a_place_name_is_a_small_label_that_wraps_to_stay_by_its_door() -> void:
	for place_id: String in VillageSigns.PLACE_IDS:
		var label: WordLabel = _label_of(data["places"][place_id])
		assert_not_null(label, "« %s » est écrit sur son enseigne" % place_id)
		assert_lte(label.font_size(), VillageSigns.SIGN_FONT_SIZE, "%s : un texte de petite enseigne" % place_id)


func test_no_place_sign_wraps_inside_a_word() -> void:
	for place_id: String in VillageSigns.PLACE_IDS:
		var label: WordLabel = _label_of(data["places"][place_id])
		var text_width: float = (label.get_node("Text") as Label).custom_minimum_size.x
		assert_gte(text_width, label.widest_word_width(), "« %s » : chaque mot tient entier sur sa ligne" % data["places"][place_id])
		var lines: int = (label.get_node("Text") as Label).get_line_count()
		assert_lte(lines, data["places"][place_id].split(" ", false).size(), "« %s » : on ne passe à la ligne qu'entre deux mots" % data["places"][place_id])


func test_no_sign_shows_over_a_card() -> void:
	var bakery: Vector3 = _crossing_spots()[0]
	for card_phase: RoundScene.Phase in [RoundScene.Phase.EXERCISE, RoundScene.Phase.RETURN]:
		round_scene.phase = card_phase
		await _walk_to(bakery)
		for sign_text: WorldText in round_scene.signs().signs():
			assert_false(sign_text.visible, "« %s » est caché pendant une carte" % sign_text.text)
	round_scene.phase = RoundScene.Phase.IDLE
	await _walk_to(bakery)
	assert_true(_sign_named("Street_bakery").visible)


func _a_sign_seen_by_a_camera() -> WorldText:
	var board_text: WorldText = WorldText.new()
	board_text.text = "Le Lac"
	board_text.board = Vector2(1.8, 0.4)
	round_scene.signs().add_child(board_text)
	board_text.global_position = Vector3(0.0, 41.0, 0.0)
	var camera: Camera3D = Camera3D.new()
	round_scene.signs().add_child(camera)
	camera.global_position = Vector3(0.0, 41.0, 8.0)
	camera.make_current()
	await wait_physics_frames(3)
	return board_text


func test_a_tree_in_front_of_a_sign_hides_its_words() -> void:
	var board_text: WorldText = await _a_sign_seen_by_a_camera()
	assert_true(_label_of("Le Lac").visible, "rien devant : le panneau se lit")
	Solids.foliage(board_text.get_parent() as Node3D, [Solids.crown(1.0, 0.0)]).global_position = Vector3(0.0, 41.0, 4.0)
	await wait_physics_frames(3)
	assert_false(_label_of("Le Lac").visible, "les lettres ne flottent pas sur les feuilles")


func test_a_sign_seen_from_its_edge_hides_its_words() -> void:
	var board_text: WorldText = await _a_sign_seen_by_a_camera()
	board_text.rotation.y = PI * 0.5
	await wait_physics_frames(3)
	assert_false(_label_of("Le Lac").visible, "les lettres ne dépassent pas de la planche")


func test_every_tree_crown_can_hide_a_sign_and_never_stops_the_postman() -> void:
	for kind: String in ["Lindens", "Poplars", "Willows", "AppleTrees"]:
		var plants: PaintedGroup = round_scene.signs().get_parent().find_child(kind, true, false) as PaintedGroup
		var crowns: Array[Node] = plants.get_children().filter(func(body: Node) -> bool: return (body as StaticBody3D).collision_layer == Solids.FOLIAGE)
		assert_eq(crowns.size(), 1, kind)
		assert_eq(crowns[0].get_child_count(), plants.spots.size(), kind)
	assert_eq(round_scene.postman().collision_mask & Solids.FOLIAGE, 0)
