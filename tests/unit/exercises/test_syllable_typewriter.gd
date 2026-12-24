extends GutTest
## #89 : le gabarit `syllable_typewriter` se joue à la manette seule (stick + bouton A), lit la lettre,
## « Réécouter » relit le mot à tout moment, une mauvaise syllabe est sans pénalité, et l'exercice
## est dans une tournée normale pour les mots de la semaine.

const SCENE: PackedScene = preload("res://scenes/exercises/syllable_typewriter/syllable_typewriter.tscn")
const GATEAU: Dictionary = {"id": "gateau", "text": "gâteau", "display": "le gâteau", "syllables": ["gâ", "teau"]}
const PETIT: Dictionary = {"id": "petit", "text": "petit", "display": "le petit", "syllables": ["pe", "tit"]}

var exercise: SyllableTypewriter
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	exercise = SCENE.instantiate() as SyllableTypewriter
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(exercise)
	watch_signals(exercise)


func _start(items: Array = [GATEAU], help_level: int = 0, context: Variant = null) -> void:
	exercise.start(ExerciseRequest.new(SyllableTypewriter.TEMPLATE_ID, items, help_level, context, 1))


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


## Va sur la puce `chip` au stick, puis la tape avec A.
func _pick(chip: String) -> void:
	var index: int = exercise.chip_texts().find(chip)
	assert_true(index >= 0, "la puce « %s » est proposée (%s)" % [chip, exercise.chip_texts()])
	for i: int in exercise.chip_texts().size():
		_push(JOY_AXIS_LEFT_X, -1.0)
	for i: int in index:
		_push(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(exercise.focused_label().text, chip)
	await _press_a()


func _a_wrong_chip() -> String:
	for chip: String in exercise.chip_texts():
		if chip != exercise.puzzle().expected():
			return chip
	return ""


func test_the_letter_is_read_aloud_with_its_sentence_and_shows_a_blank() -> void:
	_start()
	assert_eq(spoken, ["Complète la lettre. Cher facteur, apporte-moi le gâteau."] as Array[String])
	assert_eq(exercise.blank_text(), "____", "un blanc, pas le mot")
	assert_eq(get_node("/root/ReadAloud").last_instruction, "Complète la lettre. Cher facteur, apporte-moi le gâteau.")


func test_listen_reads_the_word_aloud_at_any_time() -> void:
	_start()
	spoken.clear()
	_push(JOY_AXIS_LEFT_Y, -1.0)  # de la rangée des puces à « Réécouter »
	assert_eq(exercise.focused_label().text, "Réécouter")
	await _press_a()
	assert_eq(spoken, ["le gâteau"] as Array[String])
	# Après une syllabe tapée, encore.
	_push(JOY_AXIS_LEFT_Y, 1.0)
	await _pick("gâ")
	spoken.clear()
	_push(JOY_AXIS_LEFT_Y, -1.0)
	await _press_a()
	assert_eq(spoken, ["le gâteau"] as Array[String])
	assert_eq(exercise.focused_label().read_text(), "le gâteau", "le bouton de lecture lit aussi le mot")


func test_the_chips_are_the_right_syllable_and_its_look_alikes() -> void:
	_start()
	await _pick("gâ")
	var chips: Array = Array(exercise.chip_texts())
	chips.sort()
	assert_eq(chips, ["tau", "teau", "to", "tô"])


func test_the_picked_syllable_appears_in_the_blank_in_colored_syllables() -> void:
	_start()
	await _pick("gâ")
	assert_eq(exercise.blank_text(), "gâ")
	await _pick("teau")
	assert_eq(exercise.blank_text(), "gâteau")
	var blank: WordLabel = exercise.get_node("%Blank") as WordLabel
	assert_true(blank.colored_syllables)
	assert_eq(blank.syllables_by_word()[0], PackedStringArray(["gâ", "teau"]))


func test_a_wrong_syllable_reacts_rereads_the_word_and_costs_nothing() -> void:
	_start()
	await _pick("gâ")
	spoken.clear()
	await _pick("tau")
	assert_eq(exercise.bubble_text(), SyllableTypewriter.ERROR_LINE, "réaction drôle")
	assert_true(spoken.size() >= 1 and " ".join(spoken).contains("le gâteau"), "le mot est relu : %s" % [spoken])
	assert_eq(exercise.blank_text(), "gâ", "rien n'est tapé, on réessaie")
	assert_false(exercise.is_finished())
	await _pick("teau")
	assert_true(exercise.is_finished())
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success, "réussi sans qu'on montre la réponse")
	assert_eq(result.attempts, 2)
	assert_false(result.help_used.has(RetryFlow.ANSWER_SHOWN))


func test_a_wrong_syllable_gives_a_hint_with_one_look_alike_less() -> void:
	_start()
	await _pick("gâ")
	var before: int = exercise.chip_texts().size()
	await _pick("tau")
	assert_eq(exercise.chip_texts().size(), before - 1)
	assert_true(exercise.chip_texts().has("teau"))
	assert_eq(exercise.results()[0].help_used, ["fewer_decoys"] as Array[String])


func test_after_the_syllables_a_few_letters_finish_the_word() -> void:
	_start([PETIT])
	await _pick("pe")
	await _pick("ti")
	assert_false(exercise.is_finished(), "il reste la lettre de la fin")
	assert_eq(exercise.blank_text(), "peti")
	assert_true(exercise.chip_texts().has("t"))
	for chip: String in exercise.chip_texts():
		assert_eq(chip.length(), 1)
	await _pick("t")
	assert_eq(exercise.blank_text(), "petit")
	assert_true(exercise.is_finished())


func test_after_three_wrong_picks_the_answer_is_shown_read_and_confirmed_by_the_child() -> void:
	_start()
	await _pick("gâ")
	for i: int in 3:
		await _pick(_a_wrong_chip())
	assert_eq(exercise.blank_text(), "gâteau", "la bonne réponse est montrée")
	assert_true(" ".join(spoken).contains(SyllableTypewriter.SHOW_ANSWER_LINE))
	assert_false(exercise.is_finished(), "l'enfant la valide lui-même")
	await _press_a()
	assert_true(exercise.is_finished())
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.help_used.has(RetryFlow.ANSWER_SHOWN))


func test_the_next_word_follows_the_first() -> void:
	_start([GATEAU, PETIT])
	await _pick("gâ")
	await _pick("teau")
	assert_false(exercise.is_finished())
	assert_eq(exercise.blank_text(), "____")
	assert_eq(exercise.puzzle().word_id, "petit")
	await _pick("pe")
	await _pick("ti")
	await _pick("t")
	assert_true(exercise.is_finished())


func test_mission_context_lines_replace_the_defaults() -> void:
	_start([GATEAU], 0, {"lines": {"error": ["Hihi !"], "hint": "Écoute bien : {word}.", "success": ["Super !"]}})
	await _pick("gâ")
	spoken.clear()
	await _pick("tau")
	assert_eq(exercise.bubble_text(), "Hihi !")
	assert_true(" ".join(spoken).contains("Écoute bien : le gâteau."))


func test_the_template_is_registered_and_planned_in_a_normal_round_for_the_weeks_words() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_true(registry.has("syllable_typewriter"))
	assert_true(registry.ids_for_stage("rebuild").has("syllable_typewriter"))
	var week: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/week_ce2.json"))
	var progress := {}
	for w: Dictionary in week["words"]:
		var record: Dictionary = WordProgress.new_record("2026-12-21")
		record["stage"] = "rebuild"
		progress[w["id"]] = record
	var seen := false
	for seed: int in 40:
		var plan: SessionPlan = SessionPlanner.make_plan(seed, "practice", week["words"], progress, registry, "2026-12-21", week["rule_id"])
		plan = SessionPlanner.fill_round(plan, week["words"], progress, registry, RoundBuilder.ITEMS_PER_DELIVERY)
		if plan.templates().has("syllable_typewriter"):
			seen = true
			break
	assert_true(seen, "un mot à l'étape « recomposer » peut jouer la machine à syllabes dans une tournée")
