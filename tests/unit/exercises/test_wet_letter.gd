extends GutTest
## Le gabarit `wet_letter` lit sa consigne, fait choisir la forme conjuguée, joue la séquence
## non punitive de l'erreur et rend un résultat pour la progression.

const Probe := preload("res://tests/unit/exercises/choice_probe.gd")
const RULE_PATH: String = "res://data/rules/imparfait_2e_groupe.json"
const CONTEXT_PATH: String = "res://data/contexts/maison_farine_lettre.json"

var exercise: Exercise
var spoken: Array[String] = []
var context_lines: Dictionary


func before_each() -> void:
	spoken.clear()
	context_lines = JSON.parse_string(FileAccess.get_file_as_string(CONTEXT_PATH))["lines"]
	exercise = ExerciseRegistry.create_default().instantiate("wet_letter")
	exercise.set(&"speaker", func(text: String) -> void: spoken.append(text))
	add_child_autofree(exercise)
	watch_signals(exercise)


func _item(id: String) -> Dictionary:
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		if item["id"] == id:
			return item
	return {}


func _start(id: String = "nous_finissions", help_level: int = 0) -> Dictionary:
	exercise.start(ExerciseRequest.new("wet_letter", [_item(id)], help_level, null, 4))
	return exercise.get(&"question")


func _wrong(question: Dictionary) -> String:
	for text: String in exercise.call(&"choice_texts"):
		if text != question["answer"]:
			return text
	return ""


func _labels() -> Array[WordLabel]:
	var out: Array[WordLabel] = []
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if exercise.is_ancestor_of(node) and (node as WordLabel).is_visible_in_tree():
			out.append(node as WordLabel)
	return out


func test_registered_for_the_rule_stage() -> void:
	assert_true(ExerciseRegistry.create_default().ids_for_stage("rule").has("wet_letter"))
	assert_not_null(exercise, "la scène du gabarit étend Exercise")


func test_instructions_are_read_aloud_without_the_answer() -> void:
	var q: Dictionary = _start()
	assert_eq(spoken.size(), 1)
	assert_string_contains(spoken[0], context_lines["intro"], "la consigne est lue")
	assert_string_contains(spoken[0], q["prompt"], "le verbe et le pronom sont lus")
	assert_false(spoken[0].contains("finissions"), "la réponse n'est pas donnée")
	var reader: Node = get_tree().root.get_node(^"ReadAloud")
	assert_eq(reader.get(&"last_instruction"), spoken[0], "le bouton de lecture relit la consigne")


func test_the_child_chooses_among_the_right_form_and_its_distractors() -> void:
	var q: Dictionary = _start()
	var shown: Array = Array(exercise.call(&"choice_texts"))
	shown.sort()
	assert_eq(shown, ["finissaient", "finissiez", "finissions"] as Array)
	assert_has(shown, q["answer"])


func test_every_shown_label_is_a_read_aloud_target_on_white_with_its_syllables() -> void:
	_start()
	var texts: Array[String] = []
	for label: WordLabel in _labels():
		texts.append(label.text)
	for choice: String in exercise.call(&"choice_texts"):
		assert_has(texts, choice)
	assert_has(texts, context_lines["intro"])
	for label: WordLabel in _labels():
		if exercise.call(&"choice_texts").has(label.text):
			assert_true(label.colored_syllables, "la forme s'affiche avec ses syllabes")
			assert_eq("".join(label.syllables), label.text)
			assert_eq(label.read_text(), "nous " + label.text, "elle se lit avec son pronom")


func test_the_blank_sentence_reads_the_prompt_not_the_answer() -> void:
	var q: Dictionary = _start()
	for label: WordLabel in _labels():
		if label.text == q["sentence_blank"]:
			assert_eq(label.read_text(), q["prompt"])
			return
	fail_test("la phrase à trou n'est pas affichée")


func test_right_form_finishes_with_a_first_try_success() -> void:
	var q: Dictionary = _start()
	await exercise.call(&"choose", q["answer"])
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_eq(result.item_id, "nous_finissions")
	assert_true(result.success)
	assert_eq(result.attempts, 1)


func test_wrong_form_plays_the_never_punish_sequence_then_a_new_try() -> void:
	var q: Dictionary = _start()
	spoken.clear()
	await exercise.call(&"choose", _wrong(q))
	assert_signal_not_emitted(exercise, "finished", "une erreur ne termine pas l'exercice")
	assert_signal_emitted(exercise, "item_missed")
	assert_eq(spoken.size(), 1, "réaction, réécoute et indice en une seule lecture")
	assert_true(Array(context_lines["error"]).any(func(l: String) -> bool: return spoken[0].contains(l)),
		"l'habitant réagit avec une réplique drôle")
	assert_string_contains(spoken[0], q["phrase"], "la bonne forme est relue avec son pronom")
	assert_string_contains(spoken[0], "Avec nous, finir fait finissions : nous finissions.", "l'indice : la règle de la personne, lue")
	assert_has(Array(exercise.call(&"choice_texts")), q["answer"])

	await exercise.call(&"choose", _wrong(q))
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 2, "deuxième indice : un intrus de moins")

	await exercise.call(&"choose", q["answer"])
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 3)
	assert_eq(result.help_used, ["rule_explanation", "fewer_decoys"] as Array[String])


func test_after_the_last_try_the_answer_is_shown_and_validated_by_the_child() -> void:
	var q: Dictionary = _start("nous_finissions", 3)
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


func test_wrong_choices_are_kept_for_the_word_progress() -> void:
	var q: Dictionary = _start()
	var wrong_text: String = _wrong(q)
	await exercise.call(&"choose", wrong_text)
	await exercise.call(&"choose", q["answer"])
	var result: ExerciseResult = exercise.results()[0]
	assert_eq(result.wrong, [wrong_text] as Array[String])


func test_a_wrong_form_says_the_right_form_with_its_person_and_the_rule_aloud_and_on_screen() -> void:
	var rule: Dictionary = RuleCatalog.load_rule("etre_avoir_present")
	var vous_etre: Dictionary = {}
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		if item["pronoun"] == "vous" and item["infinitive"] == "être":
			vous_etre = item
	exercise.start(ExerciseRequest.new("wet_letter", [vous_etre], 0, null, 4))
	spoken.clear()
	await exercise.call(&"choose", "avez")
	var lesson: String = "Avec vous, être fait êtes : vous êtes."
	assert_string_contains(spoken[0], lesson, "dite à voix haute")
	var shown: Array[WordLabel] = _labels().filter(func(l: WordLabel) -> bool: return l.text == lesson)
	assert_eq(shown.size(), 1, "et montrée")
	assert_eq(ReadAloud.last_instruction, lesson, "la ligne se rouvre avec le bouton de lecture")
	assert_eq(exercise.results()[0].wrong, ["avez"] as Array[String])


func _choices_row() -> Control:
	return exercise.get_node(^"%Choices")


func _right_form() -> WordLabel:
	return exercise.call(&"choice_label", exercise.get(&"question")["answer"])


func _first_wrong_form() -> void:
	await exercise.call(&"choose", _wrong(exercise.get(&"question")))


func _fresh_save_items() -> Array[Dictionary]:
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))
	return ConjugationChoice.items_from_rule(rule).slice(0, 3)


func test_the_form_pointed_by_the_mouse_or_the_pad_is_unmistakable_and_the_only_one() -> void:
	_start()
	Probe.assert_the_pointed_choice_is_unmistakable(self, exercise, _choices_row())


func test_answering_wrong_hinting_and_answering_right_move_no_form() -> void:
	_start()
	var steps: Array[Callable] = [_first_wrong_form, _first_wrong_form, _first_wrong_form, func() -> void: await exercise.call(&"choose", exercise.get(&"question")["answer"])]
	await Probe.assert_nothing_moves(self, _choices_row(), steps)


func test_a_fresh_save_finishes_the_wet_letter_with_the_mouse_alone() -> void:
	exercise.start(ExerciseRequest.new("wet_letter", _fresh_save_items(), 0, null, 4))
	await Probe.assert_mouse_alone_finishes(self, exercise, 3, _right_form)


func test_a_fresh_save_finishes_the_wet_letter_with_the_keyboard_or_pad_alone() -> void:
	exercise.start(ExerciseRequest.new("wet_letter", _fresh_save_items(), 0, null, 4))
	await Probe.assert_pad_alone_finishes(self, exercise, _choices_row(), 3, _right_form)


func test_the_lesson_line_of_every_person_names_the_person_the_verb_and_the_form() -> void:
	assert_eq(ConjugationChoice.lesson_line({"pronoun": "j'", "infinitive": "avoir", "form": "ai"}), "Avec je, avoir fait ai : j'ai.")
	assert_eq(ConjugationChoice.lesson_line({"pronoun": "tu", "infinitive": "être", "form": "es"}), "Avec tu, être fait es : tu es.")
