extends GutTest
## P1-08 : le gabarit `fix_label` se joue à la manette seule, lit ses consignes, suit la
## séquence non punitive de l'erreur et rend un résultat que Progress enregistre pour le mot.

const SCENE: PackedScene = preload("res://scenes/exercises/fix_label/fix_label.tscn")
const CHAPEAU: Dictionary = {
	"id": "chapeau",
	"text": "chapeau",
	"display": "le chapeau",
	"syllables": ["cha", "peau"],
	"distractors": ["chapo", "chapau"],
}

var exercise: FixLabel
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	exercise = SCENE.instantiate() as FixLabel
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(exercise)
	watch_signals(exercise)


func _start(items: Array = [CHAPEAU], help_level: int = 0, context: Variant = null) -> void:
	exercise.start(ExerciseRequest.new(FixLabel.TEMPLATE_ID, items, help_level, context, 1))


# --- La manette, rien d'autre : stick gauche et bouton A ---


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	exercise._input(event)


func _push(axis: JoyAxis, value: float) -> void:
	_stick(axis, value)
	_stick(axis, value * 0.8)  # le stick tenu ne fait qu'un pas
	_stick(axis, 0.0)


func _press_a() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	exercise._input(event)
	await wait_process_frames(1)


## Va sur le morceau `piece` au stick, puis le pose avec A.
func _pick(piece: String) -> void:
	var index: int = exercise.piece_texts().find(piece)
	assert_true(index >= 0, "le morceau « %s » est proposé (%s)" % [piece, exercise.piece_texts()])
	for i: int in exercise.piece_texts().size():
		_push(JOY_AXIS_LEFT_X, -1.0)
	for i: int in index:
		_push(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(exercise.focused_label().text, piece)
	await _press_a()


func _a_wrong_piece() -> String:
	for piece: String in exercise.piece_texts():
		if not exercise.puzzle().syllables.has(piece):
			return piece
	return ""


# --- Consignes lues ---


func test_the_instruction_is_read_aloud_with_the_word_to_rebuild() -> void:
	_start()
	assert_eq(spoken, ["Recolle l'étiquette du colis : le chapeau."] as Array[String])
	var reader: Node = get_node("/root/ReadAloud")
	assert_eq(reader.last_instruction, "Recolle l'étiquette du colis : le chapeau.",
		"le bouton de lecture la relit quand rien n'est visé")
	var instruction: WordLabel = exercise.get_node("%Instruction") as WordLabel
	assert_eq(instruction.text, "Recolle l'étiquette du colis.", "le mot n'est pas écrit : on l'entend")
	assert_eq(instruction.read_text(), "Recolle l'étiquette du colis : le chapeau.")


func test_every_text_on_screen_is_a_read_aloud_target() -> void:
	_start()
	await wait_process_frames(1)
	var texts: Array[String] = []
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		var label: WordLabel = node as WordLabel
		if exercise.is_ancestor_of(label) and label.is_visible_in_tree() and label.text != "":
			texts.append(label.text)
	texts.sort()
	assert_eq(texts, ["Recolle l'étiquette du colis.", "cha", "pau", "peau", "po"] as Array[String])


func test_read_aloud_reads_the_piece_under_the_cursor() -> void:
	_start()
	await wait_process_frames(1)
	var reader: Node = get_node("/root/ReadAloud")
	assert_eq(reader.pick_target(), exercise.focused_label(), "le curseur est le focus lu par `read_aloud`")


# --- Manette seule ---


func test_the_label_is_fixed_with_the_stick_and_the_a_button_only() -> void:
	_start()
	await _pick("cha")
	assert_eq(exercise.slot_texts(), PackedStringArray(["cha", ""]))
	await _pick("peau")
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_eq(result.item_id, "chapeau")
	assert_true(result.success)
	assert_eq(result.attempts, 1)
	assert_eq(spoken[-1], FixLabel.SUCCESS_LINE)


func test_a_held_stick_moves_the_cursor_one_step() -> void:
	_start()
	var first: String = exercise.focused_label().text
	_stick(JOY_AXIS_LEFT_X, 1.0)
	_stick(JOY_AXIS_LEFT_X, 0.9)
	_stick(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(exercise.focused_label().text, exercise.piece_texts()[1])
	assert_ne(exercise.focused_label().text, first)


func test_a_placed_piece_can_be_taken_back_from_the_label() -> void:
	_start()
	await _pick("po")
	_push(JOY_AXIS_LEFT_Y, -1.0)  # vers le haut : l'étiquette
	for i: int in 2:
		_push(JOY_AXIS_LEFT_X, -1.0)
	assert_eq(exercise.focused_label().text, "po")
	await _press_a()
	assert_eq(exercise.slot_texts(), PackedStringArray(["", ""]))
	assert_true(exercise.piece_texts().has("po"))
	assert_eq(exercise.puzzle().placed.count(""), 2, "rien n'a été compté comme une réponse")


# --- L'erreur ne punit jamais ---


func test_an_error_reacts_rereads_hints_and_lets_the_child_retry() -> void:
	_start()
	await _pick("cha")
	await _pick(_a_wrong_piece())
	assert_signal_not_emitted(exercise, "finished", "une erreur ne termine pas l'exercice")
	assert_eq(spoken[-1], "%s le chapeau %s" % [FixLabel.ERROR_LINE, FixLabel.HINT_LINES[FixLabelPuzzle.HINT_FEWER_DECOYS]],
		"réaction drôle, mot relu, indice, dans l'ordre")
	assert_eq(exercise.bubble_text(), FixLabel.ERROR_LINE, "l'habitant réagit dans sa bulle")
	assert_eq(exercise.slot_texts(), PackedStringArray(["", ""]), "on réessaie sur une étiquette vide")
	assert_eq(exercise.piece_texts().size(), 3, "indice : un intrus en moins")

	await _pick("cha")
	await _pick("peau")
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 2)
	assert_eq(result.help_used, [FixLabelPuzzle.HINT_FEWER_DECOYS] as Array[String])


func test_after_three_tries_the_answer_is_shown_and_the_child_validates_it() -> void:
	_start()
	await _pick("cha")
	await _pick(_a_wrong_piece())
	await _pick("cha")
	await _pick(_a_wrong_piece())
	assert_eq(exercise.slot_texts(), PackedStringArray(["cha", ""]), "deuxième indice : le début est donné")
	await _pick(_a_wrong_piece())
	assert_eq(exercise.slot_texts(), PackedStringArray(["cha", "peau"]), "la bonne réponse est montrée")
	assert_true(spoken[-1].contains("%s le chapeau" % FixLabel.SHOW_ANSWER_LINE), "et lue : %s" % spoken[-1])
	assert_eq(exercise.bubble_text(), FixLabel.CONFIRM_LINE)
	assert_signal_not_emitted(exercise, "finished", "on termine sur une réussite, pas sur l'échec")

	await _press_a()
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success, "réponse montrée : pas réussi seul")
	assert_eq(result.attempts, 3)
	assert_eq(result.help_used, [
		FixLabelPuzzle.HINT_FEWER_DECOYS, FixLabelPuzzle.HINT_FIRST_SYLLABLE, RetryFlow.ANSWER_SHOWN,
	] as Array[String])
	assert_eq(spoken[-1], FixLabel.SUCCESS_LINE)


func test_mission_context_lines_replace_the_default_ones() -> void:
	var context: Dictionary = {"lines": {
		"hint": "Écoute bien le mot : {word}.",
		"error": ["Ça sent la chaussette !"],
		"success": ["Merci, petit facteur !"],
	}}
	_start([CHAPEAU], 0, context)
	await _pick("cha")
	await _pick(_a_wrong_piece())
	assert_true(spoken[-1].begins_with("Ça sent la chaussette ! Écoute bien le mot : le chapeau."), spoken[-1])
	await _pick("cha")
	await _pick("peau")
	assert_eq(spoken[-1], "Merci, petit facteur !")


func test_several_words_follow_one_another() -> void:
	_start([CHAPEAU, {"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]}], 3)
	await _pick("cha")
	await _pick("peau")
	assert_signal_not_emitted(exercise, "finished")
	assert_eq(spoken[-1], "%s Recolle l'étiquette du colis : gâteau." % FixLabel.SUCCESS_LINE)
	await _pick("gâ")
	await _pick("teau")
	assert_signal_emitted(exercise, "finished")
	var ids: Array = exercise.results().map(func(r: ExerciseResult) -> String: return r.item_id)
	assert_eq(ids, ["chapeau", "gateau"])


# --- Le résultat va dans la progression du mot ---


func test_the_result_is_recorded_in_the_word_progress() -> void:
	_start()
	await _pick("cha")
	var wrong_piece: String = _a_wrong_piece()
	await _pick(wrong_piece)
	await _pick("cha")
	await _pick("peau")
	var results: Array = get_signal_parameters(exercise, "finished")[0]
	assert_eq((results[0] as ExerciseResult).wrong, ["cha" + wrong_piece] as Array[String], "l'assemblage raté, d'un seul mot")
	var progress: Node = load("res://scripts/core/progress.gd").new()
	add_child_autofree(progress)
	progress.apply_results(results, FixLabel.TEMPLATE_ID, "2026-12-21", "42")
	var record: Dictionary = progress.get_record("chapeau")
	assert_eq(record["history"], [
		{"date": "2026-12-21", "template": "fix_label", "success": true, "attempts": 2, "wrong": ["cha" + wrong_piece]},
	])


func test_fix_label_is_in_the_default_registry() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_eq(registry.ids_for_stage("rebuild"), PackedStringArray(["fix_label"]))
	var instance: Exercise = registry.instantiate("fix_label")
	assert_true(instance is FixLabel)
	instance.free()
