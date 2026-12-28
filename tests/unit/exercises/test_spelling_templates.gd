extends GutTest
## #62 : les gabarits `odd_one_out`, `tricky_part` et `letter_stamps` lisent leur consigne, font
## choisir (ou tamponner), jouent la séquence non punitive de l'erreur et finissent sur une réussite.

const Probe := preload("res://tests/unit/exercises/choice_probe.gd")
const CHAPEAU: Dictionary = {
	"id": "chapeau", "text": "chapeau", "display": "le chapeau",
	"syllables": ["cha", "peau"], "distractors": ["chapo", "chapaux"],
}
const CONTEXTS: Dictionary = {
	"odd_one_out": "res://data/contexts/poste_intrus.json",
	"tricky_part": "res://data/contexts/poste_piege.json",
	"letter_stamps": "res://data/contexts/poste_tampons.json",
}

var exercise: Exercise
var spoken: Array[String] = []


func _open(template: String, help_level: int = 0) -> Exercise:
	return _open_request(ExerciseRequest.new(template, [CHAPEAU], help_level, null, 4))


func _open_request(request: ExerciseRequest) -> Exercise:
	spoken.clear()
	exercise = ExerciseRegistry.create_default().instantiate(request.template_id)
	exercise.set(&"speaker", func(text: String) -> void: spoken.append(text))
	add_child_autofree(exercise)
	watch_signals(exercise)
	exercise.start(request)
	return exercise


func _lines(template: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CONTEXTS[template]))["lines"]


func _wrong_choice() -> String:
	var answer: String = exercise.get(&"question")["answer"]
	for text: String in exercise.call(&"choice_texts"):
		if text != answer:
			return text
	return ""


## Un tampon qui n'est pas la prochaine bonne lettre.
func _wrong_stamp() -> String:
	for text: String in exercise.call(&"choice_texts"):
		if text != exercise.call(&"next_letter"):
			return text
	return ""


func test_the_three_templates_are_registered_for_their_stages() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_true(registry.ids_for_stage("recognize").has("odd_one_out"))
	assert_true(registry.ids_for_stage("rebuild").has("tricky_part"))
	assert_true(registry.ids_for_stage("rebuild").has("letter_stamps"))
	assert_true(registry.ids_for_stage("write").has("letter_stamps"))
	for id: String in CONTEXTS:
		var instance: Node = registry.instantiate(id)
		assert_not_null(instance, id)
		if instance != null:
			instance.free()


# --- ouverte seule (démo, capture de la preuve) ---


func test_each_template_opens_alone_with_a_demo_word_and_stays_silent() -> void:
	for template: String in CONTEXTS:
		var scene: Exercise = ExerciseRegistry.create_default().instantiate(template)
		add_child_autofree(scene)
		scene.call(&"_start_demo")
		assert_false(Array(scene.call(&"choice_texts")).is_empty(), "%s montre des choix" % template)
		assert_ne(scene.call(&"bubble_text"), "", "%s a sa réplique" % template)


# --- odd_one_out ---


func test_odd_one_out_shows_three_parcels_and_the_right_one_delivers() -> void:
	_open("odd_one_out")
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 3)
	assert_eq(exercise.call(&"prompt_text"), "", "le mot est entendu, pas écrit")
	for text: String in ["chapeau", "chapo", "chapaux"]:
		assert_true(Array(exercise.call(&"choice_texts")).has(text), text)
	await exercise.call(&"choose", "chapeau")
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 1)


func test_odd_one_out_reads_the_instruction_and_the_word_and_every_parcel_reads_as_the_word() -> void:
	_open("odd_one_out")
	assert_eq(spoken.size(), 1)
	assert_string_contains(spoken[0], _lines("odd_one_out")["intro"])
	assert_string_contains(spoken[0], "le chapeau")
	var reader: Node = get_tree().root.get_node(^"ReadAloud")
	assert_eq(reader.get(&"last_instruction"), "%s le chapeau" % _lines("odd_one_out")["intro"])
	var labels := 0
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if exercise.is_ancestor_of(node) and (node as WordLabel).is_visible_in_tree():
			labels += 1
			if (node as WordLabel).text in ["chapo", "chapaux", "chapeau"]:
				assert_eq((node as WordLabel).read_text(), "le chapeau", "une mauvaise graphie sonne comme le mot")
	assert_eq(labels, 4, "la bulle et les trois colis se lisent")


func _choices_row() -> Control:
	return exercise.get_node(^"%Choices")


func _right_parcel() -> WordLabel:
	return exercise.call(&"choice_label", exercise.get(&"question")["answer"])


func _wrong_parcel() -> void:
	await exercise.call(&"choose", _wrong_choice())


func test_the_parcel_pointed_by_the_mouse_or_the_pad_is_unmistakable_and_the_only_one() -> void:
	_open("odd_one_out")
	Probe.assert_the_pointed_choice_is_unmistakable(self, exercise, _choices_row())


func test_answering_wrong_hinting_and_answering_right_move_no_parcel() -> void:
	_open("odd_one_out")
	var steps: Array[Callable] = [_wrong_parcel, _wrong_parcel, _wrong_parcel, func() -> void: await exercise.call(&"choose", exercise.get(&"question")["answer"])]
	await Probe.assert_nothing_moves(self, _choices_row(), steps)


func test_a_fresh_save_finishes_the_odd_one_out_with_the_mouse_alone() -> void:
	_open_request(SampleWeek.request_for("odd_one_out", 3))
	await Probe.assert_mouse_alone_finishes(self, exercise, 3, _right_parcel)


func test_a_fresh_save_finishes_the_odd_one_out_with_the_keyboard_or_pad_alone() -> void:
	_open_request(SampleWeek.request_for("odd_one_out", 3))
	await Probe.assert_pad_alone_finishes(self, exercise, _choices_row(), 3, _right_parcel)


func test_odd_one_out_error_sequence_reacts_rereads_hints_then_succeeds() -> void:
	_open("odd_one_out")
	spoken.clear()
	await exercise.call(&"choose", _wrong_choice())
	assert_signal_not_emitted(exercise, "finished")
	assert_eq(spoken.size(), 1, "réaction, mot relu : une seule lecture")
	var error_line: String = spoken[0]
	assert_true(Array(_lines("odd_one_out")["error"]).any(func(l: String) -> bool: return error_line.contains(l)), "réaction drôle")
	assert_string_contains(error_line, "Écoute bien le mot : le chapeau", "le mot est relu")
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 2, "indice : un colis de moins")
	await exercise.call(&"choose", "chapeau")
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 2)
	assert_eq(result.help_used, [SpellingPuzzle.HINT_FEWER_DECOYS] as Array[String])


func test_odd_one_out_shows_the_answer_after_the_last_try_and_the_child_validates_it() -> void:
	_open("odd_one_out")
	for i: int in 3:
		await exercise.call(&"choose", _wrong_choice())
	assert_eq(exercise.call(&"choice_texts"), PackedStringArray(["chapeau"]))
	assert_eq(exercise.call(&"prompt_text"), "chapeau", "le bon mot est montré")
	assert_signal_not_emitted(exercise, "finished")
	await exercise.call(&"choose", "chapeau")
	assert_signal_emitted(exercise, "finished", "on finit toujours sur une réussite")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success)
	assert_has(result.help_used, RetryFlow.ANSWER_SHOWN)


# --- tricky_part ---


func test_tricky_part_shows_the_blank_word_and_the_right_piece_completes_it() -> void:
	_open("tricky_part")
	assert_eq(exercise.call(&"prompt_text"), "chap _ _ _")
	var pieces: Array = Array(exercise.call(&"choice_texts"))
	pieces.sort()
	assert_eq(pieces, ["aux", "eau", "o"], "trois morceaux : eau, o, aux")
	assert_string_contains(spoken[0], "le chapeau", "le mot est lu")
	await exercise.call(&"choose", "eau")
	assert_signal_emitted(exercise, "finished")
	assert_true(exercise.results()[0].success)
	assert_eq(exercise.call(&"prompt_text"), "chapeau", "le mot est complet")


func test_tricky_part_error_sequence_and_shown_answer() -> void:
	_open("tricky_part", 3)
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 2, "l'aide maximale réduit les intrus")
	spoken.clear()
	await exercise.call(&"choose", _wrong_choice())
	assert_string_contains(spoken[0], "Écoute bien le mot : le chapeau")
	assert_true(Array(_lines("tricky_part")["error"]).any(func(l: String) -> bool: return spoken[0].contains(l)))
	await exercise.call(&"choose", _wrong_choice())
	await exercise.call(&"choose", _wrong_choice())
	assert_eq(exercise.call(&"choice_texts"), PackedStringArray(["eau"]), "la bonne réponse est montrée")
	await exercise.call(&"choose", "eau")
	assert_signal_emitted(exercise, "finished")
	assert_has(exercise.results()[0].help_used, RetryFlow.ANSWER_SHOWN)


# --- letter_stamps ---


func test_letter_stamps_compose_the_word_letter_by_letter() -> void:
	_open("letter_stamps")
	assert_eq(exercise.call(&"prompt_text"), "_ _ _ _ _ _ _", "le bordereau est vide")
	assert_eq(Array(exercise.call(&"choice_texts")).size(), 6 + 4, "les lettres du mot et quatre intrus")
	await exercise.call(&"choose", "c")
	await exercise.call(&"choose", "h")
	assert_eq(exercise.call(&"prompt_text"), "c h _ _ _ _ _")
	assert_signal_not_emitted(exercise, "finished")
	for letter: String in "apeau":
		await exercise.call(&"choose", letter)
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 1, "réussi du premier coup")
	assert_eq(exercise.call(&"prompt_text"), "chapeau")


func test_letter_stamps_refuse_a_wrong_letter_gently_and_hint_the_next_right_one() -> void:
	_open("letter_stamps")
	await exercise.call(&"choose", "c")
	spoken.clear()
	var wrong: String = _wrong_stamp()
	await exercise.call(&"choose", wrong)
	assert_eq(exercise.call(&"prompt_text"), "c _ _ _ _ _ _", "la mauvaise lettre n'est pas posée, la bonne reste")
	assert_signal_not_emitted(exercise, "finished")
	assert_true(Array(_lines("letter_stamps")["error"]).any(func(l: String) -> bool: return spoken[0].contains(l)), "réaction drôle")
	assert_string_contains(spoken[0], "Écoute bien le mot : le chapeau", "le mot est relu")
	assert_eq(exercise.call(&"highlighted_stamp"), "h", "la prochaine bonne lettre est éclairée")
	await exercise.call(&"choose", "h")
	assert_eq(exercise.call(&"highlighted_stamp"), "", "le tampon posé, plus d'indice")
	for letter: String in "apeau":
		await exercise.call(&"choose", letter)
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 2)
	assert_eq(result.help_used, [SpellingPuzzle.HINT_NEXT_LETTER] as Array[String])


func test_letter_stamps_show_the_word_after_three_wrong_letters_and_the_child_copies_it() -> void:
	_open("letter_stamps")
	for i: int in 3:
		await exercise.call(&"choose", _wrong_stamp())
	assert_signal_not_emitted(exercise, "finished")
	assert_eq(exercise.call(&"prompt_text"), "_ _ _ _ _ _ _", "le bordereau est vide : à recopier")
	assert_true(spoken[-1].contains("le chapeau"), "le mot est lu")
	assert_eq(exercise.call(&"highlighted_stamp"), "c", "la première lettre à recopier est éclairée")
	await exercise.call(&"choose", _wrong_stamp())
	assert_signal_not_emitted(exercise, "finished", "recopier : se tromper ne punit pas")
	for letter: String in "chapeau":
		await exercise.call(&"choose", letter)
	assert_signal_emitted(exercise, "finished", "on finit toujours sur une réussite")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success)
	assert_has(result.help_used, RetryFlow.ANSWER_SHOWN)


func test_letter_stamp_reads_as_its_letter() -> void:
	_open("letter_stamps")
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if exercise.is_ancestor_of(node) and (node as WordLabel).text.length() == 1:
			assert_eq((node as WordLabel).read_text(), (node as WordLabel).text)


func test_a_spelling_mistake_shows_the_tricky_letters_of_the_word_not_only_the_word() -> void:
	var gateau: Dictionary = {"id": "gateau", "text": "gâteau", "display": "le gâteau", "syllables": ["gâ", "teau"], "tricky": [3, 6]}
	exercise = ExerciseRegistry.create_default().instantiate("odd_one_out")
	exercise.set(&"speaker", func(text: String) -> void: spoken.append(text))
	add_child_autofree(exercise)
	exercise.start(ExerciseRequest.new("odd_one_out", [gateau], 0, null, 4))
	spoken.clear()
	await exercise.call(&"choose", _wrong_choice())
	var hint: String = "Attention à « eau » dans gâteau."
	assert_eq(SpellingPuzzle.tricky_hint(gateau), hint)
	assert_string_contains(spoken[0], hint, "dit à voix haute")
	assert_eq((exercise.get_node(^"%Hint") as WordLabel).text, hint, "et montré")
	assert_false((exercise.get_node(^"%Hint") as WordLabel).is_concealed())


func test_the_tricky_letters_default_to_the_ambiguous_sound_of_the_word() -> void:
	assert_eq(SpellingPuzzle.tricky_hint(CHAPEAU), "Attention à « eau » dans chapeau.")
