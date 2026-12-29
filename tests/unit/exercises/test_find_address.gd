extends GutTest
## P1-07 : le gabarit `find_address`. Livrer = lire : l'enfant trouve la maison du mot demandé.
## Consigne lue ; une mauvaise maison donne réaction drôle, mot relu, indice, nouvel essai ;
## au bout de 3 essais la bonne maison est montrée, lue, et l'enfant la valide ; le résultat
## part dans la progression du mot.

const SCENE: PackedScene = preload("res://scenes/exercises/find_address/find_address.tscn")
const Probe := preload("res://tests/unit/exercises/choice_probe.gd")
const CHAPEAU: Dictionary = {"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]}
const GATEAU: Dictionary = {"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]}
const CHEVAL: Dictionary = {"id": "cheval", "text": "cheval", "syllables": ["che", "val"]}
const LINES: Dictionary = {
	"intro": "Trouve la maison de : {word}.",
	"hint": "Écoute bien : {word}.",
	"error": ["Oups, c'est la maison du chat !"],
	"success": ["Bravo !"],
}

var exercise: FindAddress
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	exercise = SCENE.instantiate() as FindAddress
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(exercise)
	watch_signals(exercise)


func _request(items: Array, decoys: Array = [], help_level: int = 0) -> ExerciseRequest:
	var request := ExerciseRequest.new("find_address", items, help_level, {"lines": LINES}, 7)
	request.decoys = decoys
	return request


func _start_chapeau() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	await wait_process_frames(1)
	spoken.clear()


func test_registered_in_the_registry() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_true(registry.has("find_address"))
	assert_eq(registry.stages_of("find_address"), PackedStringArray(["hear", "recognize"]))
	var instance: Exercise = registry.instantiate("find_address")
	assert_true(instance is FindAddress, "le registre crée le gabarit depuis sa scène")
	instance.free()


func test_the_right_address_moves_around_so_the_child_has_to_read() -> void:
	var places: Dictionary = {}
	for seed: int in 12:
		var request: ExerciseRequest = _request([CHAPEAU], [GATEAU, CHEVAL])
		request.seed = seed
		exercise.start(request)
		places[exercise.visible_addresses().find("chapeau")] = true
	assert_eq(places.size(), 3)


func test_the_thanks_for_one_word_leave_before_the_next_word_is_asked() -> void:
	exercise.start(_request([CHAPEAU, GATEAU], [CHEVAL]))
	exercise.choose("chapeau")
	await wait_process_frames(2)
	assert_eq(exercise.current_id, "gateau")
	assert_true((exercise.get_node("Layout/Bubble") as WordLabel).is_concealed())


func test_two_words_of_a_delivery_do_not_share_the_same_order() -> void:
	var same_place: int = 0
	for seed: int in 12:
		var request: ExerciseRequest = _request([CHAPEAU, GATEAU], [CHEVAL, {"id": "maison", "text": "maison", "syllables": ["mai", "son"]}])
		request.seed = seed
		exercise.start(request)
		var first: int = exercise.visible_addresses().find("chapeau")
		exercise.current_id = "gateau"
		exercise._build_street()
		same_place += int(exercise.visible_addresses().find("gâteau") == first)
	assert_lt(same_place, 12)


func test_instructions_are_read_aloud() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	await wait_process_frames(1)
	assert_eq(spoken, ["Trouve la maison de : chapeau."] as Array[String], "la consigne est lue dès le début")
	assert_eq(exercise.instruction_text(), "Trouve la maison de : chapeau.", "et affichée")
	var reader: Node = get_tree().root.get_node("ReadAloud")
	assert_eq(reader.last_instruction, "Trouve la maison de : chapeau.",
		"le bouton de lecture la relit quand rien n'est visé")
	var addresses := exercise.visible_addresses()
	addresses.sort()
	assert_eq(addresses, PackedStringArray(["chapeau", "cheval", "gâteau"]), "une maison par mot, intrus compris")


func test_default_context_comes_from_the_data() -> void:
	var request := _request([CHAPEAU], [GATEAU])
	request.context = null
	exercise.start(request)
	await wait_process_frames(1)
	assert_false(exercise.lines.is_empty(), "les répliques viennent de data/contexts/poste_adresses.json")
	assert_eq(spoken.size(), 1)
	assert_true(spoken[0].contains("chapeau"), "la consigne du contexte par défaut nomme le mot")


func test_wrong_house_reacts_rereads_hints_and_lets_the_child_try_again() -> void:
	await _start_chapeau()
	await exercise.choose("gâteau")
	assert_eq(spoken, [
		"Oups, c'est la maison du chat !",
		"chapeau",
		"Écoute bien : chapeau.",
	] as Array[String], "réaction drôle, mot relu, indice, dans cet ordre")
	assert_true(exercise.syllables_colored(), "premier indice : syllabes colorées")
	assert_false(exercise.is_finished(), "une erreur ne termine pas l'exercice")

	await exercise.choose("cheval")
	assert_false(exercise.visible_addresses().has("cheval"), "deuxième indice : une maison de moins")
	assert_eq(exercise.current_id, "chapeau", "l'enfant réessaie le même mot")

	await exercise.choose("chapeau")
	assert_true(exercise.is_finished())
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 3)
	assert_eq(result.help_used, ["colored_syllables", "fewer_decoys"] as Array[String])


func test_after_three_tries_the_answer_is_shown_read_and_validated() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	await wait_process_frames(1)
	await exercise.choose("gâteau")
	await exercise.choose("cheval")
	# Le deuxième indice a retiré « cheval » : il ne reste qu'un intrus à choisir.
	spoken.clear()
	await exercise.choose("gâteau")
	assert_eq(exercise.visible_addresses(), PackedStringArray(["chapeau"]), "seule la bonne maison reste")
	assert_eq(spoken[-1], "chapeau", "la bonne réponse est lue")
	assert_signal_emitted_with_parameters(exercise, "house_shown", ["chapeau"])
	assert_false(exercise.is_finished(), "on attend que l'enfant valide lui-même")

	await exercise.choose("chapeau")
	assert_true(exercise.is_finished(), "la manche finit sur une réussite : l'enfant a livré")
	assert_eq(spoken[-1], "Bravo !")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success, "réponse montrée : pas réussi seul")
	assert_eq(result.attempts, 3)
	assert_true(result.help_used.has(RetryFlow.ANSWER_SHOWN))


func test_each_item_is_found_in_turn() -> void:
	exercise.start(_request([CHAPEAU, GATEAU]))
	await wait_process_frames(1)
	await exercise.choose("chapeau")
	assert_eq(exercise.current_id, "gateau")
	assert_eq(spoken[-1], "Trouve la maison de : gâteau.", "la consigne suivante est lue")
	await exercise.choose("gâteau")
	assert_signal_emitted(exercise, "finished")
	assert_eq(get_signal_parameters(exercise, "finished")[0].size(), 2, "un résultat par item")


func test_the_result_is_recorded_in_the_word_progress() -> void:
	await _start_chapeau()
	await exercise.choose("gâteau")
	await exercise.choose("chapeau")
	var progress: Node = load("res://scripts/core/progress.gd").new()
	add_child_autofree(progress)
	progress.apply_results(exercise.results(), "find_address", "2026-12-21", "42")
	var record: Dictionary = progress.get_record("chapeau")
	assert_eq(record["history"].size(), 1, "la manche est écrite dans la fiche du mot visé (son id)")
	assert_eq(record["history"][0], {"date": "2026-12-21", "template": "find_address", "success": true, "attempts": 2, "wrong": ["gâteau"]})
	assert_true(progress.get_record("gateau").is_empty(), "l'intrus choisi par erreur n'a pas de fiche")


func test_same_seed_same_street() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	var other: FindAddress = SCENE.instantiate() as FindAddress
	other.speaker = func(_text: String) -> void: pass
	add_child_autofree(other)
	other.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	assert_eq(other.visible_addresses(), exercise.visible_addresses())


func test_a_street_shows_a_handful_of_addresses_with_the_target_among_them() -> void:
	var items: Array = [CHAPEAU, GATEAU, CHEVAL, {"id": "bateau", "text": "bateau"}, {"id": "oiseau", "text": "oiseau"}]
	var decoys: Array = [{"id": "petit", "text": "petit"}, {"id": "maison", "text": "maison"}, {"id": "toujours", "text": "toujours"}]
	exercise.start(_request(items, decoys))
	await wait_process_frames(1)
	for item: Dictionary in items:
		assert_eq(exercise.current_id, item["id"])
		var addresses: PackedStringArray = exercise.visible_addresses()
		assert_lte(addresses.size(), RoundBuilder.DELIVERY_DECOYS + 1, "au plus quelques adresses, pas toute la liste")
		assert_gte(addresses.size(), 3)
		assert_true(addresses.has(item["text"]), "la rue porte le mot visé")
		await exercise.choose(item["text"])


func test_in_every_place_the_addresses_are_shown_at_the_normal_word_size_and_stay_on_screen(building: String = use_parameters(PlaceSets.BY_BUILDING.keys())) -> void:
	var place: PlaceSet = (load(PlaceSets.BY_BUILDING[building]) as PackedScene).instantiate() as PlaceSet
	var frame: Rect2 = place.exercise_frame
	place.free()
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	add_child_autofree(screen)
	var host := Control.new()
	screen.add_child(host)
	ExerciseFrame.anchor_to(host, frame)
	var reference: WordLabel = (load("res://scenes/ui/word_label.tscn") as PackedScene).instantiate() as WordLabel
	add_child_autofree(reference)
	await wait_process_frames(2)
	for file: String in DirAccess.get_files_at("res://data/contexts"):
		var context: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/contexts/" + file))
		if not (context["templates"] as Array).has("find_address") or context["place"] != "maison":
			continue
		var opened := SCENE.instantiate() as FindAddress
		opened.speaker = func(_text: String) -> void: pass
		host.add_child(opened)
		ExerciseFrame.fit_layers(opened, frame)
		var request := ExerciseRequest.new("find_address", [CHAPEAU, GATEAU, CHEVAL], 0, context, 7)
		request.decoys = [{"id": "ordinateur", "text": "ordinateur"}, {"id": "boulangerie", "text": "boulangerie"}, {"id": "maison", "text": "maison"}]
		opened.start(request)
		ExerciseFrame.fit_page(opened, host)
		await wait_process_frames(2)
		assert_eq(opened.scale, Vector2.ONE, "%s, %s : la page garde sa taille normale" % [building, file])
		var frame_rect := Rect2(host.global_position, host.size)
		for house: Node in opened.get_node("Layout/Street").get_children():
			var label: WordLabel = house as WordLabel
			assert_eq(label.font_size() * label.get_global_transform().get_scale().x / label.scale.x, float(reference.font_size()), "%s, %s : %s à la taille des autres mots" % [building, file, label.text])
			assert_true(frame_rect.encloses(label.get_global_rect()), "%s, %s : %s reste dans le cadre" % [building, file, label.text])
		for text_label: String in ["Instruction", "Bubble"]:
			var shown: Control = opened.get_node("Layout/" + text_label)
			if shown.visible:
				assert_true(frame_rect.encloses(shown.get_global_rect()), "%s, %s : %s reste dans le cadre" % [building, file, text_label])
		opened.queue_free()
		await wait_process_frames(1)


func test_every_house_find_address_instruction_asks_for_the_word_on_something_of_the_place() -> void:
	var checked: int = 0
	for file: String in DirAccess.get_files_at("res://data/contexts"):
		var context: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/contexts/" + file))
		if not (context["templates"] as Array).has("find_address") or context["place"] != "maison":
			continue
		var intro: String = context["lines"]["intro"]
		assert_true(intro.ends_with(", trouve le mot : {word}."), "%s : une phrase qui demande le mot" % file)
		assert_true(intro.ends_with("."), file)
		checked += 1
	assert_eq(checked, 18)


func _street() -> Control:
	return exercise.get_node(^"Layout/Street")


func _right_house() -> WordLabel:
	for word: Dictionary in exercise.request.items:
		if word["id"] == exercise.current_id:
			return exercise.house_label(word["text"])
	return null


func test_the_house_pointed_by_the_mouse_or_the_pad_is_unmistakable_and_the_only_one() -> void:
	await _start_chapeau()
	Probe.assert_the_pointed_choice_is_unmistakable(self, exercise, _street())


func test_answering_wrong_hinting_and_answering_right_move_no_house() -> void:
	await _start_chapeau()
	var steps: Array[Callable] = []
	for address: String in ["gâteau", "cheval", "gâteau", "chapeau"]:
		steps.append(exercise.choose.bind(address))
	await Probe.assert_nothing_moves(self, _street(), steps)


func test_the_whole_delivery_of_a_fresh_save_finishes_with_the_mouse_alone() -> void:
	exercise.start(SampleWeek.request_for("find_address", 3))
	await Probe.assert_mouse_alone_finishes(self, exercise, 3, _right_house)


func test_the_whole_delivery_of_a_fresh_save_finishes_with_the_keyboard_or_pad_alone() -> void:
	exercise.start(SampleWeek.request_for("find_address", 3))
	await Probe.assert_pad_alone_finishes(self, exercise, _street(), 3, _right_house)
