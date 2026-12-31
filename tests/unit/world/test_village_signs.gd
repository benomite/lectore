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
	for crossing: Dictionary in VillageSigns.signposts:
		var street_id: String = str(crossing["street"])
		for i: int in crossing["arrows"].size():
			var place_name: String = data["places"][crossing["arrows"][i][0]]
			var expected: String = "%s %s" % [VillageSigns.LEFT_ARROW, place_name] if crossing["arrows"][i][1] == VillageSigns.LEFT else "%s %s" % [place_name, VillageSigns.RIGHT_ARROW]
			assert_eq(_sign_named("Arrow_%s_%d" % [street_id, i]).text, expected)


func test_every_arrow_points_toward_its_place() -> void:
	for crossing: Dictionary in VillageSigns.signposts:
		for arrow: Array in crossing["arrows"]:
			var direction: float = signf(_place_x(str(arrow[0])) - (crossing["at"] as Vector2).x)
			assert_eq(direction, float(arrow[1]), "à %s, la flèche vers %s montre le bon côté" % [crossing["street"], arrow[0]])


func test_every_place_is_pointed_to_by_a_crossing() -> void:
	var pointed: Array[String] = []
	for crossing: Dictionary in VillageSigns.signposts:
		for arrow: Array in crossing["arrows"]:
			pointed.append(str(arrow[0]))
	for place_id: String in data["places"]:
		assert_true(pointed.has(place_id), "un carrefour mène à %s" % place_id)


func _place_x(place_id: String) -> float:
	if VillageSigns.PLACE_IDS.has(place_id):
		return round_scene.door_of(place_id).x
	return round_scene.get_node("Village/WorldView/World/PostOfficeSquare/" + place_id).global_position.x


func test_the_read_button_says_the_name_without_the_arrow() -> void:
	assert_eq(_sign_named("Arrow_bridge_0").text, "%s %s" % [data["places"]["HouseB"], VillageSigns.RIGHT_ARROW])
	assert_eq(_sign_named("Arrow_bridge_0").read_text(), data["places"]["HouseB"])
	assert_eq(_sign_named("Street_bridge").read_text(), data["streets"]["bridge"])


func test_a_sign_can_be_read_only_near_the_postman_but_always_stays_on_its_board() -> void:
	var signs: VillageSigns = round_scene.signs()
	signs.update_near(_sign_named("Street_bridge").global_position, true)
	assert_true(_sign_named("Street_bridge").aimable)
	assert_false(_sign_named("Street_pond").aimable)
	for sign_text: WorldText in signs.signs():
		assert_true(sign_text.is_visible_in_tree(), "« %s » : une planche n'est jamais vide" % sign_text.text)


func test_door_arrow_and_map_say_the_same_name() -> void:
	var map: VillageMap = round_scene.village_map()
	for place_id: String in VillageSigns.PLACE_IDS:
		assert_eq(_sign_named("Place_%s" % place_id).text, data["places"][place_id])
		assert_eq(map.names[place_id], data["places"][place_id])
	for crossing: Dictionary in VillageSigns.signposts:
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


func test_every_word_fits_on_its_sheet_and_every_sheet_on_its_board() -> void:
	for sign_text: WorldText in round_scene.signs().signs():
		var board: Vector3 = (sign_text.get_parent() as MeshInstance3D).mesh.get_aabb().size
		var letters: Vector2 = sign_text.letters_size()
		assert_lte(letters.x, sign_text.sheet.x, "« %s » tient dans la largeur" % sign_text.text)
		assert_lte(letters.y, sign_text.sheet.y, "« %s » tient sur une ligne" % sign_text.text)
		var painted: Vector3 = (sign_text.get_node("Paper") as MeshInstance3D).mesh.get_aabb().size
		assert_almost_eq(Vector2(painted.x, painted.y), Vector2(board.x, board.y), Vector2.ONE * 0.001, "la peinture épouse la planche")


func test_every_sign_of_the_village_is_the_same_wood_with_the_same_writing() -> void:
	var looks: Dictionary = {}
	for board: MeshInstance3D in round_scene.signs().boards():
		var wood: ShaderMaterial = board.get_active_material(0) as ShaderMaterial
		var letters: Label3D = board.get_child(0).get_node("Letters") as Label3D
		looks[[wood.get_shader_parameter(&"tint"), letters.font_size, letters.pixel_size, letters.modulate]] = true
	assert_eq(looks.size(), 1)


func test_the_boards_of_a_post_touch_each_other_without_a_hole() -> void:
	for crossing: Node3D in round_scene.signs().crossings():
		var heights: Array[float] = []
		for board: Node in crossing.find_children("Board_*", "MeshInstance3D", true, false):
			heights.append((board as Node3D).position.y)
		heights.sort()
		for i: int in range(1, heights.size()):
			assert_between(heights[i] - heights[i - 1], VillageSigns.BOARD.y, VillageSigns.BOARD.y * 1.2, crossing.name)


func test_no_sign_is_read_during_a_card() -> void:
	var bakery: WorldText = _sign_named("Street_bridge")
	round_scene.postman().global_position = VillageRelief.on_ground(bakery.global_position + Vector3(1.5, 0.0, 1.0))
	for card_phase: RoundScene.Phase in [RoundScene.Phase.EXERCISE, RoundScene.Phase.RETURN]:
		round_scene.phase = card_phase
		await wait_physics_frames(3)
		for sign_text: WorldText in round_scene.signs().signs():
			assert_false(sign_text.is_readable(), "« %s » laisse la place à la carte" % sign_text.text)
	round_scene.phase = RoundScene.Phase.IDLE
	await wait_physics_frames(3)
	assert_true(bakery.aimable)


func _a_sign_seen_by_a_camera() -> WorldText:
	var board_text: WorldText = WorldText.new()
	board_text.text = "Le Lac"
	round_scene.signs().add_child(board_text)
	board_text.global_position = Vector3(0.0, 61.0, 0.0)
	var camera: Camera3D = Camera3D.new()
	round_scene.signs().add_child(camera)
	camera.global_position = Vector3(0.0, 61.0, 8.0)
	camera.make_current()
	await wait_physics_frames(3)
	return board_text


func test_a_sign_behind_a_tree_is_not_read() -> void:
	var board_text: WorldText = await _a_sign_seen_by_a_camera()
	assert_true(board_text.is_readable(), "rien devant : le panneau se lit")
	Solids.foliage(board_text.get_parent() as Node3D, [Solids.crown(1.0, -1.0, 1.0)]).global_position = Vector3(0.0, 61.0, 4.0)
	await wait_physics_frames(3)
	assert_false(board_text.is_readable(), "caché par les feuilles, il ne se lit plus")


func test_a_sign_seen_from_its_edge_or_its_back_is_not_read() -> void:
	var board_text: WorldText = await _a_sign_seen_by_a_camera()
	for turned: float in [PI * 0.5, PI]:
		board_text.rotation.y = turned
		await wait_physics_frames(3)
		assert_false(board_text.is_readable())


func test_every_tree_crown_can_hide_a_sign_and_never_stops_the_postman() -> void:
	for kind: String in ["Lindens", "Poplars", "Willows", "AppleTrees"]:
		var plants: PaintedGroup = round_scene.signs().get_parent().find_child(kind, true, false) as PaintedGroup
		var crowns: Array[Node] = plants.get_children().filter(func(body: Node) -> bool: return (body as StaticBody3D).collision_layer == Solids.FOLIAGE)
		assert_eq(crowns.size(), 1, kind)
		assert_eq(crowns[0].get_child_count(), plants.spots.size(), kind)
	assert_eq(round_scene.postman().collision_mask & Solids.FOLIAGE, 0)


func test_no_other_board_stands_behind_the_words_of_an_exercise() -> void:
	var signs_node: VillageSigns = round_scene.signs()
	var building: Building = signs_node.get_parent().find_child("HouseA", true, false) as Building
	var doorstep: Doorstep = Doorstep.of(building)
	add_child_autofree(doorstep)
	signs_node.make_room_for(doorstep, "HouseA")
	var hidden: Array = signs_node.boards().filter(func(board: MeshInstance3D) -> bool: return not board.is_visible_in_tree())
	assert_gt(hidden.size(), 1, "son enseigne et le carrefour voisin")
	signs_node.bring_back()
	for board: MeshInstance3D in signs_node.boards():
		assert_true(board.is_visible_in_tree(), board.name)
