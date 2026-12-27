extends GutTest
## P2 « Se repérer » : la carte du village se remplit à mesure que l'enfant livre. Les lieux livrés
## sont gardés dans le profil ; la carte (au tableau de la carte, `interact`, en temps libre) nomme ceux-là sur des
## étiquettes nettes et laisse les autres en brouillard, sans nom.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const MAX_ACTIONS: int = 60

var round_scene: RoundScene
var director: Node
var state: Node
var save_dir: String = ""


func before_each() -> void:
	# Sous .godot/ (ignoré par git) : inscriptible même dans le bac à sable d'un agent.
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/map_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _start_round() -> void:
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.director = director
	round_scene.speaker = _mute
	round_scene.wait_for_speech = false
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", _mute))
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func _mute(_text: String) -> void:
	pass


func _go_to(place: String) -> void:
	round_scene.postman().global_position = round_scene.door_of(place) + Vector3(0, 0, 0.6)
	await wait_physics_frames(3)


func _fail_everything(exercise: Exercise) -> void:
	for id: String in exercise.request.item_ids():
		for attempt in RetryFlow.DEFAULT_MAX_ATTEMPTS:
			await exercise.answer(id, false)
		await exercise.confirm_answer(id)
	await wait_process_frames(3)


## Joue la tournée jusqu'au temps libre.
func _play_to_free() -> void:
	round_scene.start(5)
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				await _go_to(round_scene.target)
			RoundScene.Phase.EXERCISE:
				await _fail_everything(round_scene.exercise)
			RoundScene.Phase.RETURN:
				var screen: RoundReturn = round_scene.return_screen()
				screen.min_show_s = 0.0
				while screen.visible:
					screen.close()
			RoundScene.Phase.FREE:
				break
		if round_scene.phase == RoundScene.Phase.FREE:
			break
	await wait_physics_frames(2)


# --- Le profil garde les lieux livrés ---


func test_post_office_is_always_known_and_delivered_places_are_saved_and_loaded() -> void:
	state.load_all()
	assert_eq(state.known_places(), ["PostOffice"] as Array[String], "au début, seulement le bureau de poste")
	state.record_place("HouseB")
	state.record_place("HouseB")
	state.record_place("PostOffice")
	state.record_place("")
	assert_eq(state.known_places(), ["PostOffice", "HouseB"] as Array[String], "pas de doublon, pas de lieu vide")
	var reloaded: Node = autofree(GAME_STATE.new())
	reloaded.save_dir = save_dir
	reloaded.progress = autofree(PROGRESS.new())
	reloaded.load_all()
	assert_eq(reloaded.known_places(), ["PostOffice", "HouseB"] as Array[String], "relu depuis la sauvegarde")


func test_an_old_profile_loads_with_only_the_post_office() -> void:
	SaveStore.write_json(save_dir, SaveStore.PROFILE_FILE, {"version": 1, "rewards": ["casquette"], "week_offset": 2})
	state.load_all()
	assert_eq(state.known_places(), ["PostOffice"] as Array[String])
	assert_eq(state.rewards, ["casquette"] as Array[String], "le reste du profil est intact")
	assert_false(state.map_introduced)


# --- Une livraison enregistre son lieu ---


func test_a_completed_delivery_records_its_place() -> void:
	await _start_round()
	round_scene.start(5)
	await _fail_everything(round_scene.exercise)  # le tri, au bureau de poste
	assert_eq(round_scene.phase, RoundScene.Phase.WALK)
	assert_eq(state.known_places(), ["PostOffice"] as Array[String], "rien de livré encore")
	var house: String = round_scene.target
	await _go_to(house)
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE)
	assert_false(state.places.has(house), "pas avant la fin de la livraison")
	await _fail_everything(round_scene.exercise)
	assert_true(state.places.has(house), "%s est livrée : la carte la connaît" % house)
	assert_true(state.known_places().has(house))


# --- La carte ---


func test_the_map_shows_labels_only_for_delivered_places_and_marks_the_postman() -> void:
	await _start_round()
	var map: VillageMap = round_scene.village_map()
	assert_eq(map.places.size(), 7, "les 7 lieux sont lus dans les Building de la scène")
	map.open(["PostOffice", "HouseB"] as Array[String], Vector2(-13, 1.8))
	assert_true(map.is_open())
	assert_eq(map.label_texts(), ["Bureau de poste", "Atelier de la rivière"] as Array[String], "seuls les lieux livrés ont un nom")
	assert_null(map.label_for("HouseA"), "le lieu pas livré reste sans étiquette")
	assert_null(map.label_for("HouseC"))
	var label: WordLabel = map.label_for("HouseB")
	assert_true(label.is_in_group(WordLabel.TARGET_GROUP), "une vraie étiquette nette, que le bouton de lecture lit")
	assert_null(label.material, "jamais de matériau ni de shader sur un mot")
	map.open(["PostOffice", "HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"] as Array[String], Vector2(0, 0))
	assert_eq(map.label_texts().size(), 7, "tout livré : tout est nommé")
	assert_eq(map.label_texts().slice(4), ["Moulin de Basile", "Ferme de Rose", "Bibliothèque de Mila"] as Array[String], "le moulin, la ferme et la bibliothèque ont leur nom sur la carte")
	assert_true(map.get_node("Root/Marks/PostmanMark").visible)


func test_the_postman_mark_moves_with_the_postman() -> void:
	await _start_round()
	var map: VillageMap = round_scene.village_map()
	map.open(["PostOffice"] as Array[String], Vector2(-13, 0))
	var west: Vector2 = map.postman_mark_position()
	map.open(["PostOffice"] as Array[String], Vector2(13, 0))
	assert_gt(map.postman_mark_position().x, west.x + 100.0, "plus à l'est sur la carte")


func test_read_aloud_reads_the_nearest_label_to_the_postman() -> void:
	await _start_round()
	var map: VillageMap = round_scene.village_map()
	var spoken: Array[String] = []
	map.speaker = func(text: String) -> void: spoken.append(text)
	map.open(["PostOffice", "HouseA", "HouseB", "HouseC"] as Array[String], Vector2(13, 1.8))
	assert_eq(map.read_aloud(), "Jardin de Papi Gaston", "le facteur est près de la maison C")
	assert_eq(spoken, ["Jardin de Papi Gaston"] as Array[String])
	assert_false(map.aim("Inconnu"), "pas d'étiquette, pas de visée")
	assert_true(map.aim("PostOffice"))
	assert_eq(map.read_aloud(), "Bureau de poste", "l'étiquette visée passe avant")


func test_the_map_opens_at_the_map_board_with_interact_and_closes_with_interact_or_walking_away() -> void:
	await _start_round()
	var map: VillageMap = round_scene.village_map()
	assert_false(round_scene.toggle_map(), "pas de carte avant le temps libre")
	await _play_to_free()
	assert_eq(round_scene.phase, RoundScene.Phase.FREE)
	round_scene.postman().global_position = Vector3(-6.0, 0, 6.0)
	await wait_physics_frames(2)
	assert_false(round_scene.near_map_board())
	_press(&"interact")
	assert_false(map.is_open(), "loin du tableau, interact n'ouvre rien")
	round_scene.postman().global_position = round_scene._map_board.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 0.6)
	await wait_physics_frames(2)
	assert_true(round_scene.near_map_board())
	_press(&"interact")
	assert_true(map.is_open(), "interact devant le tableau l'ouvre")
	assert_true(round_scene.postman().controlled, "pas de bouton de plus : le facteur reste libre")
	_press(&"interact")
	assert_false(map.is_open(), "interact la referme")
	_press(&"interact")
	assert_true(map.is_open())
	round_scene.postman().global_position = Vector3(0, 0, 6.0)
	await wait_physics_frames(2)
	assert_false(map.is_open(), "s'éloigner la referme")
	round_scene.postman().global_position = round_scene._map_board.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 0.6)
	await wait_physics_frames(2)
	round_scene.toggle_map()
	var shown: Array[String] = []
	for house: String in ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]:
		if state.places.has(house):
			shown.append(house)
	assert_eq(map.label_texts().size(), 1 + shown.size(), "la carte nomme le bureau et les maisons livrées")


func test_read_aloud_works_inside_the_open_map() -> void:
	await _start_round()
	var spoken: Array[String] = []
	var map: VillageMap = round_scene.village_map()
	map.speaker = func(text: String) -> void: spoken.append(text)
	map.open(["PostOffice"] as Array[String], Vector2(-13, 1.8))
	var event := InputEventAction.new()
	event.action = &"read_aloud"
	event.pressed = true
	map._unhandled_input(event)
	assert_eq(spoken, ["Bureau de poste"] as Array[String])


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	# Comme le moteur : la carte (enfant) reçoit l'entrée avant la tournée ; si elle la prend, c'est fini.
	if round_scene.village_map().is_open() and action == &"interact":
		round_scene.village_map()._unhandled_input(event)
	else:
		round_scene._unhandled_input(event)


# --- La première fois, on présente le bouton ---


func test_the_map_button_is_introduced_once_written_and_read_aloud() -> void:
	await _start_round()
	var spoken: Array[String] = []
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	await _play_to_free()
	var intro: String = round_scene.map_intro_line()
	assert_string_contains(intro, InputHints.glyph(&"interact"), "le nom du bouton, donné par InputHints")
	assert_string_contains(round_scene.instruction_text(), intro, "écrite")
	assert_true(spoken.any(func(text: String) -> bool: return text.contains(intro)), "lue à voix haute")
	assert_true(state.map_introduced, "gardé dans le profil")
	# Une deuxième tournée : plus de présentation.
	spoken.clear()
	round_scene._on_return_closed()
	assert_false(round_scene.instruction_text().contains(intro), "dite une seule fois")


func test_the_map_line_names_the_button_of_the_controller_picked_up_while_it_is_shown() -> void:
	var hints: Node = get_node(^"/root/InputHints")
	hints.call(&"_switch_to", InputHints.KEYBOARD, -1)
	await _start_round()
	await _play_to_free()
	var on_keyboard: String = round_scene.map_intro_line()
	assert_string_contains(round_scene.instruction_text(), on_keyboard, "au clavier, la phrase nomme sa touche")
	hints.call(&"_switch_to", InputHints.DUALSENSE, 0)
	var on_pad: String = round_scene.map_intro_line()
	assert_string_contains(on_pad, "Croix", "le nom du bouton de la manette")
	assert_string_contains(round_scene.instruction_text(), on_pad, "la manette prise en main : son bouton")
	assert_false(round_scene.instruction_text().contains(on_keyboard), "plus de touche du clavier")
	assert_string_contains(str(get_node(^"/root/ReadAloud").get(&"last_instruction")), on_pad, "relue avec le bon bouton")
	hints.call(&"_switch_to", InputHints.KEYBOARD, -1)


func test_every_device_has_an_intro_line_naming_its_own_button() -> void:
	await _start_round()
	var hints: Node = get_node(^"/root/InputHints")
	for device: StringName in [InputHints.KEYBOARD, InputHints.XBOX, InputHints.SWITCH_PRO, InputHints.DUALSENSE, InputHints.GENERIC]:
		hints.call(&"_switch_to", device, -1)
		assert_string_contains(round_scene.map_intro_line(), InputHints.glyph_for(device, &"interact"), String(device))
		assert_false(round_scene.map_intro_line().contains("{"), "aucun repère laissé : %s" % device)
	hints.call(&"_switch_to", InputHints.KEYBOARD, -1)


func test_entering_free_time_says_what_there_is_to_do() -> void:
	await _start_round()
	await _play_to_free()
	var text: String = round_scene.instruction_text()
	for thing: String in ["carte", "habitants", "cartes postales"]:
		assert_string_contains(text, thing)


func test_the_first_postcard_is_hidden_near_the_post_office() -> void:
	await _start_round()
	await _play_to_free()
	var card: Dictionary = state.next_postcard()
	var at: Array = card["position"]
	var from_door: Vector2 = Vector2(float(at[0]), float(at[1])) - Vector2(round_scene.door_of("PostOffice").x, round_scene.door_of("PostOffice").z)
	assert_lt(from_door.length(), 6.0, "à quelques pas de la porte du bureau de poste")
