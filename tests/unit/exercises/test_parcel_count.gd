extends GutTest
## P1-09 : le gabarit `parcel_count` lit sa consigne, fait choisir la forme au bon nombre,
## joue la séquence non punitive de l'erreur et rend un résultat pour la progression du mot.

const Probe := preload("res://tests/unit/exercises/choice_probe.gd")
const RULE_PATH: String = "res://data/rules/pluriel_s_x.json"
const CONTEXT_PATH: String = "res://data/contexts/poste_guichet.json"
const ProgressScript := preload("res://scripts/core/progress.gd")

var exercise: Exercise
var spoken: Array[String] = []
var context_lines: Dictionary


func before_each() -> void:
	spoken.clear()
	context_lines = JSON.parse_string(FileAccess.get_file_as_string(CONTEXT_PATH))["lines"]
	exercise = ExerciseRegistry.create_default().instantiate("parcel_count")
	exercise.set(&"speaker", func(text: String) -> void: spoken.append(text))
	add_child_autofree(exercise)
	watch_signals(exercise)


func _item(id: String) -> Dictionary:
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))
	for item: Dictionary in PluralChoice.items_from_rule(rule):
		if item["id"] == id:
			return item
	return {}


func _start(id: String = "bateau", help_level: int = 0) -> Dictionary:
	exercise.start(ExerciseRequest.new("parcel_count", [_item(id)], help_level, null, 4))
	return exercise.get(&"question")


func _wrong(question: Dictionary) -> String:
	for text: String in exercise.call(&"choice_texts"):
		if text != question["answer"]:
			return text
	return ""


func test_registered_for_the_rule_stage() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_true(registry.ids_for_stage("rule").has("parcel_count"))
	assert_not_null(exercise, "la scène du gabarit étend Exercise")


func test_instructions_are_read_aloud() -> void:
	var q: Dictionary = _start()
	assert_eq(spoken.size(), 1)
	assert_string_contains(spoken[0], context_lines["intro"], "la consigne est lue")
	assert_string_contains(spoken[0], q["sentence_full"], "la phrase est lue")
	var reader: Node = get_tree().root.get_node(^"ReadAloud")
	assert_eq(reader.get(&"last_instruction"), spoken[0], "le bouton de lecture relit la consigne")


func test_every_shown_label_is_a_read_aloud_target() -> void:
	_start()
	var texts: Array[String] = []
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if exercise.is_ancestor_of(node) and (node as WordLabel).is_visible_in_tree():
			texts.append((node as WordLabel).text)
	for choice: String in exercise.call(&"choice_texts"):
		assert_has(texts, choice)
	assert_has(texts, context_lines["intro"])


func test_parcels_shown_match_the_number_in_the_sentence() -> void:
	var q: Dictionary = _start()
	assert_eq(exercise.call(&"parcel_count"), q["count"])
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 3)


func test_right_plural_form_finishes_with_a_first_try_success() -> void:
	var q: Dictionary = _start()
	assert_true(Array(exercise.call(&"choice_texts")).has(q["answer"]))
	await exercise.call(&"choose", q["answer"])
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_eq(result.item_id, "bateau")
	assert_true(result.success)
	assert_eq(result.attempts, 1)


func test_wrong_form_plays_the_never_punish_sequence() -> void:
	var q: Dictionary = _start()
	spoken.clear()
	await exercise.call(&"choose", _wrong(q))
	assert_signal_not_emitted(exercise, "finished", "une erreur ne termine pas l'exercice")
	assert_eq(spoken.size(), 1, "réaction, réécoute et indice en une seule lecture")
	assert_true(Array(context_lines["error"]).any(func(l: String) -> bool: return spoken[0].contains(l)),
		"l'habitant réagit avec une réplique drôle")
	assert_string_contains(spoken[0], q["phrase"], "le nom au bon nombre est relu")
	assert_string_contains(spoken[0], _item("bateau")["explanation"], "l'indice : la règle, lue")
	assert_true(Array(exercise.call(&"choice_texts")).has(q["answer"]), "l'enfant peut réessayer")

	await exercise.call(&"choose", _wrong(q))
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 2, "deuxième indice : un intrus de moins")

	await exercise.call(&"choose", q["answer"])
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 3)
	assert_eq(result.help_used, ["rule_explanation", "fewer_decoys"] as Array[String])


func test_after_the_last_try_the_answer_is_shown_and_validated_by_the_child() -> void:
	var q: Dictionary = _start("chat", 3)
	for i: int in 3:
		await exercise.call(&"choose", _wrong(q))
	assert_eq(exercise.call(&"choice_texts"), PackedStringArray([q["answer"]]), "seule la bonne forme reste")
	assert_string_contains(spoken[-1], q["sentence_full"], "la bonne réponse est lue")
	assert_signal_not_emitted(exercise, "finished")

	await exercise.call(&"choose", q["answer"])
	assert_signal_emitted(exercise, "finished", "on termine toujours sur une réussite")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success, "réponse montrée : pas réussi seul")
	assert_has(result.help_used, RetryFlow.ANSWER_SHOWN)


func _choices_row() -> Control:
	return exercise.get_node(^"%Choices")


func _right_name() -> WordLabel:
	return exercise.call(&"choice_label", exercise.get(&"question")["answer"])


func _first_wrong_name() -> void:
	await exercise.call(&"choose", _wrong(exercise.get(&"question")))


func _fresh_save_items() -> Array[Dictionary]:
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))
	return PluralChoice.items_from_rule(rule).slice(0, 3)


func test_the_name_pointed_by_the_mouse_or_the_pad_is_unmistakable_and_the_only_one() -> void:
	_start()
	Probe.assert_the_pointed_choice_is_unmistakable(self, exercise, _choices_row())


func test_answering_wrong_hinting_and_answering_right_move_no_name() -> void:
	_start()
	var steps: Array[Callable] = [_first_wrong_name, _first_wrong_name, _first_wrong_name, func() -> void: await exercise.call(&"choose", exercise.get(&"question")["answer"])]
	await Probe.assert_nothing_moves(self, _choices_row(), steps)


func test_a_fresh_save_finishes_the_parcel_count_with_the_mouse_alone() -> void:
	exercise.start(ExerciseRequest.new("parcel_count", _fresh_save_items(), 0, null, 4))
	await Probe.assert_mouse_alone_finishes(self, exercise, 3, _right_name)


func test_a_fresh_save_finishes_the_parcel_count_with_the_keyboard_or_pad_alone() -> void:
	exercise.start(ExerciseRequest.new("parcel_count", _fresh_save_items(), 0, null, 4))
	await Probe.assert_pad_alone_finishes(self, exercise, _choices_row(), 3, _right_name)


func test_result_is_recorded_in_the_word_progress() -> void:
	var q: Dictionary = _start("bateau")
	var wrong_text: String = _wrong(q)
	await exercise.call(&"choose", wrong_text)
	await exercise.call(&"choose", q["answer"])
	var results: Array = get_signal_parameters(exercise, "finished")[0]
	assert_eq((results[0] as ExerciseResult).wrong, [wrong_text] as Array[String])
	var progress: Node = ProgressScript.new()
	add_child_autofree(progress)
	progress.call(&"apply_results", results, "parcel_count", "2026-12-21", "42")
	var record: Dictionary = progress.call(&"get_record", "bateau")
	assert_eq(record["history"], [{"date": "2026-12-21", "template": "parcel_count", "success": true, "attempts": 2, "wrong": [wrong_text]}])
