extends GutTest
## Le gabarit `missing_word` : la lettre d'un habitant a perdu un mot ; l'enfant le choisit, le mot
## remplit le trou, la phrase se lit avant et après ; une erreur fait rire l'habitant, relit la
## phrase avec l'indice, puis l'enfant réessaie.

const Probe := preload("res://tests/unit/exercises/choice_probe.gd")
const CONTEXT_PATH: String = "res://data/contexts/maison_gaston_mot.json"
const SENTENCE: String = "Papi Gaston ___ un grand potager."

var exercise: Exercise
var spoken: Array[String] = []
var context: Dictionary


func before_each() -> void:
	PostmanName.first_name = "Mina"
	spoken.clear()
	context = JSON.parse_string(FileAccess.get_file_as_string(CONTEXT_PATH))
	exercise = ExerciseRegistry.create_default().instantiate(MissingWord.TEMPLATE)
	exercise.set(&"speaker", func(text: String) -> void: spoken.append(text))
	add_child_autofree(exercise)
	watch_signals(exercise)


func after_each() -> void:
	PostmanName.first_name = ""


func _item(text: String = SENTENCE) -> Dictionary:
	for item: Dictionary in MissingWord.items_from_rule(RuleCatalog.load_rule("etre_avoir_present")):
		if item["text"] == text:
			return item
	return {}


func _start(text: String = SENTENCE, help_level: int = 0) -> Dictionary:
	exercise.start(ExerciseRequest.new(MissingWord.TEMPLATE, [_item(text)], help_level, context, 4))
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


func _sentence_label() -> WordLabel:
	return exercise.get_node(^"%Sentence") as WordLabel


func test_registered_for_the_rule_stage() -> void:
	assert_true(ExerciseRegistry.create_default().ids_for_stage("rule").has(MissingWord.TEMPLATE))
	assert_not_null(exercise, "la scène du gabarit étend Exercise")


func test_the_letter_shows_the_sentence_with_its_gap_and_reads_it_without_the_answer() -> void:
	_start()
	assert_eq(_sentence_label().text, SENTENCE)
	assert_eq(_sentence_label().read_text(), "Papi Gaston … un grand potager.", "la phrase se lit avant, le trou en suspens")
	assert_eq(spoken.size(), 1)
	assert_string_contains(spoken[0], context["lines"]["intro"], "la consigne est lue")
	assert_string_contains(spoken[0], "Papi Gaston … un grand potager.")
	assert_false(spoken[0].contains("Gaston a un"), "la réponse n'est pas dite")
	var reader: Node = get_tree().root.get_node(^"ReadAloud")
	assert_eq(reader.get(&"last_instruction"), spoken[0], "le bouton de lecture relit la consigne")


func test_the_child_chooses_among_the_confused_words_each_read_in_its_sentence() -> void:
	_start("Mina ___ un vélo rouge.")
	var shown: Array = Array(exercise.call(&"choice_texts"))
	shown.sort()
	assert_eq(shown, ["a", "est", "à"] as Array)
	for label: WordLabel in _labels():
		if shown.has(label.text):
			assert_eq(label.read_text(), "Mina %s un vélo rouge." % label.text)
			assert_eq("".join(label.syllables), label.text, "le mot a son découpage syllabique")


func test_every_word_stays_sharp_on_a_white_label() -> void:
	_start()
	var texts: Array[String] = []
	for label: WordLabel in _labels():
		texts.append(label.text)
		var bg: StyleBoxFlat = label.get_theme_stylebox("panel") as StyleBoxFlat
		assert_eq(bg.bg_color, Palette.LABEL_BG, "%s : étiquette blanche" % label.text)
		var cursor: Node = label
		while cursor != exercise:
			if cursor is CanvasItem:
				assert_null((cursor as CanvasItem).material, "%s : aucun matériau ni shader" % label.text)
			assert_false(cursor is SubViewportContainer, "%s n'est pas dans le rendu aquarelle" % label.text)
			cursor = cursor.get_parent()
	assert_has(texts, SENTENCE)
	assert_has(texts, context["lines"]["intro"])
	for choice: String in exercise.call(&"choice_texts"):
		assert_has(texts, choice)


func test_the_right_word_fills_the_gap_and_the_whole_sentence_reads_aloud() -> void:
	var q: Dictionary = _start()
	spoken.clear()
	await exercise.call(&"choose", q["answer"])
	assert_eq(_sentence_label().text, "Papi Gaston a un grand potager.")
	assert_eq(_sentence_label().read_text(), "Papi Gaston a un grand potager.", "la phrase se lit après, complète")
	assert_true(Array(context["lines"]["success"]).any(func(l: String) -> bool: return spoken[-1].contains(l)), "l'habitant remercie")
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_eq(result.item_id, "papi_gaston_a_un_grand_potager")
	assert_true(result.success)
	assert_eq(result.attempts, 1)


func test_a_wrong_word_makes_the_inhabitant_laugh_rereads_the_sentence_with_its_hint_then_a_new_try() -> void:
	var q: Dictionary = _start()
	spoken.clear()
	await exercise.call(&"choose", _wrong(q))
	assert_signal_not_emitted(exercise, "finished", "une erreur ne termine pas l'exercice")
	assert_signal_emitted(exercise, "item_missed")
	assert_eq(spoken.size(), 1, "réaction, phrase relue et indice en une seule lecture")
	assert_true(Array(context["lines"]["error"]).any(func(l: String) -> bool: return spoken[0].contains(l)), "l'habitant réagit avec humour")
	assert_string_contains(spoken[0], "Papi Gaston … un grand potager.", "la phrase est relue")
	assert_string_contains(spoken[0], "On peut dire « avait » ? Alors c'est « a ».", "avec l'indice")
	assert_eq(_sentence_label().text, SENTENCE, "le trou attend un nouvel essai")
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 2, "tous les mots restent à choisir")

	spoken.clear()
	await exercise.call(&"choose", _wrong(q))
	assert_string_contains(spoken[0], "Papi Gaston … un grand potager.", "à chaque erreur la phrase est relue")
	assert_string_contains(spoken[0], "On peut dire « avait » ? Alors c'est « a ».", "avec l'indice")

	await exercise.call(&"choose", q["answer"])
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 3)
	assert_eq(result.wrong, [_wrong(q), _wrong(q)] as Array[String])


func test_after_the_last_try_the_answer_fills_the_gap_and_the_child_validates_it() -> void:
	var q: Dictionary = _start("Mina ___ un vélo rouge.")
	for i: int in 3:
		await exercise.call(&"choose", _wrong(q))
	assert_eq(exercise.call(&"choice_texts"), PackedStringArray([q["answer"]]), "seul le bon mot reste")
	assert_eq(_sentence_label().text, "Mina a un vélo rouge.")
	assert_string_contains(spoken[-1], "Mina a un vélo rouge.", "la phrase complète est lue")
	assert_signal_not_emitted(exercise, "finished")

	await exercise.call(&"choose", q["answer"])
	assert_signal_emitted(exercise, "finished", "on termine toujours sur une réussite")
	assert_has(exercise.results()[0].help_used, RetryFlow.ANSWER_SHOWN)


func _choices_row() -> Control:
	return exercise.get_node(^"%Choices")


func _right_word() -> WordLabel:
	return exercise.call(&"choice_label", exercise.get(&"question")["answer"])


func _wrong_word() -> void:
	await exercise.call(&"choose", _wrong(exercise.get(&"question")))


func _fresh_save_items() -> Array[Dictionary]:
	return MissingWord.items_from_rule(RuleCatalog.load_rule("etre_avoir_present")).slice(0, 3)


func test_the_word_pointed_by_the_mouse_or_the_pad_is_unmistakable_and_the_only_one() -> void:
	_start()
	Probe.assert_the_pointed_choice_is_unmistakable(self, exercise, _choices_row())


func test_answering_wrong_hinting_and_answering_right_move_no_word() -> void:
	_start()
	var steps: Array[Callable] = [_wrong_word, _wrong_word, _wrong_word, func() -> void: await exercise.call(&"choose", exercise.get(&"question")["answer"])]
	await Probe.assert_nothing_moves(self, _choices_row(), steps)


func test_a_fresh_save_finishes_the_missing_word_with_the_mouse_alone() -> void:
	exercise.start(ExerciseRequest.new(MissingWord.TEMPLATE, _fresh_save_items(), 0, context, 4))
	await Probe.assert_mouse_alone_finishes(self, exercise, 3, _right_word)


func test_a_fresh_save_finishes_the_missing_word_with_the_keyboard_or_pad_alone() -> void:
	exercise.start(ExerciseRequest.new(MissingWord.TEMPLATE, _fresh_save_items(), 0, context, 4))
	await Probe.assert_pad_alone_finishes(self, exercise, _choices_row(), 3, _right_word)


func test_a_wrong_person_form_says_the_right_form_with_its_person_aloud_and_on_screen() -> void:
	_start("Madame Farine, vous ___ fatiguée.")
	spoken.clear()
	await exercise.call(&"choose", "avez")
	var lesson: String = "Avec « vous », le verbe être se dit « êtes » : vous êtes."
	assert_string_contains(spoken[0], lesson, "dite à voix haute")
	var shown: Array[WordLabel] = _labels().filter(func(l: WordLabel) -> bool: return l.text == lesson)
	assert_eq(shown.size(), 1, "et montrée")
	assert_eq(ReadAloud.last_instruction, lesson, "la ligne se rouvre avec le bouton de lecture")
	assert_eq(exercise.results()[0].wrong, ["avez"] as Array[String])
