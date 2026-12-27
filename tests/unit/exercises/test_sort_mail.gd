extends GutTest
## #61 : le gabarit `sort_mail`, le tri du matin. 4 à 6 colis avec leur mot, 2 ou 3 cases (syllabe ou son),
## tout se lit à voix haute ; une mauvaise case fait rebondir le colis (boing rigolo), relit le mot et
## donne un indice ; quand tout est rangé, l'exercice rend ses résultats et la tournée repart.

const SCENE: PackedScene = preload("res://scenes/exercises/sort_mail/sort_mail.tscn")
const CONTEXT_PATH: String = "res://data/contexts/poste_tri.json"
const WORDS: Array = [
	{"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]},
	{"id": "chateau", "text": "château", "syllables": ["châ", "teau"]},
	{"id": "jardin", "text": "jardin", "syllables": ["jar", "din"]},
	{"id": "lapin", "text": "lapin", "syllables": ["la", "pin"]},
	{"id": "maison", "text": "maison", "syllables": ["mai", "son"]},
]

var exercise: SortMail
var spoken: Array[String] = []
var lines: Dictionary


func before_each() -> void:
	spoken.clear()
	lines = JSON.parse_string(FileAccess.get_file_as_string(CONTEXT_PATH))["lines"]
	exercise = SCENE.instantiate() as SortMail
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(exercise)
	watch_signals(exercise)


func _start(items: Array = WORDS, help_level: int = 0) -> void:
	exercise.start(ExerciseRequest.new("sort_mail", items, help_level, null, 3))
	await wait_process_frames(1)


func _wrong_hole(item_id: String) -> String:
	for hole: String in exercise.hole_labels():
		if hole != exercise.right_hole_of(item_id):
			return hole
	return ""


func _sort_everything_right() -> void:
	for id: String in exercise.waiting_ids():
		exercise.take(id)
		await exercise.drop_in(exercise.right_hole_of(id))


func test_registered_for_the_hear_stage_with_its_scene() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_true(registry.ids_for_stage("hear").has("sort_mail"))
	var instance: Exercise = registry.instantiate("sort_mail")
	assert_true(instance is SortMail, "le registre crée le gabarit depuis sa scène")
	instance.free()


func test_a_round_starts_with_parcels_and_two_or_three_labelled_holes() -> void:
	await _start()
	assert_between(exercise.waiting_ids().size(), 4, 6, "4 à 6 colis")
	assert_between(exercise.hole_labels().size(), 2, 3, "2 ou 3 cases")
	assert_eq(exercise.hole_labels().size(), 3, "ici : « ch », « in », « on »")
	var sorted_labels: Array = Array(exercise.hole_labels())
	sorted_labels.sort()
	assert_eq(sorted_labels, ["ch", "in", "on"])


func test_every_label_is_read_aloud_target_and_the_instruction_is_read() -> void:
	await _start()
	var texts: Array[String] = []
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if exercise.is_ancestor_of(node) and (node as WordLabel).is_visible_in_tree():
			texts.append((node as WordLabel).text)
	for hole: String in exercise.hole_labels():
		assert_has(texts, hole)
	for item: Dictionary in WORDS:
		assert_has(texts, item["text"])
	assert_eq(exercise.instruction_text(), lines["intro_sound"])
	assert_eq(spoken[0], lines["intro_sound"], "la consigne est lue")
	var reader: Node = get_tree().root.get_node(^"ReadAloud")
	assert_eq(reader.get(&"last_instruction"), lines["intro_sound"], "le bouton de lecture la relit")


func test_taking_a_parcel_reads_its_word_and_a_hole_reads_its_label() -> void:
	await _start()
	spoken.clear()
	exercise.take("maison")
	assert_eq(exercise.held_id, "maison")
	assert_eq(spoken, ["maison"] as Array[String])
	exercise.release()
	assert_eq(exercise.held_id, "")
	spoken.clear()
	await exercise.drop_in("on")
	assert_eq(spoken, ["on"] as Array[String], "sans colis en main, une case se lit seulement")


func test_dropping_a_parcel_in_its_pigeonhole_sorts_it() -> void:
	await _start()
	exercise.take("lapin")
	await exercise.drop_in("in")
	assert_eq(exercise.hole_of("lapin"), "in")
	assert_eq(exercise.parcels_in("in"), PackedStringArray(["lapin"]))
	assert_false(exercise.waiting_ids().has("lapin"))
	assert_eq(exercise.held_id, "")
	assert_signal_emitted(exercise, "parcel_placed")
	assert_signal_not_emitted(exercise, "finished", "il reste des colis")
	assert_has(lines["success"], exercise.bubble_text())


func test_the_gamepad_can_take_and_drop_with_the_interact_action() -> void:
	await _start()
	var label: WordLabel = null
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if exercise.is_ancestor_of(node) and (node as WordLabel).text == "jardin":
			label = node
	assert_not_null(label)
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	label.gui_input.emit(press)
	assert_eq(exercise.held_id, "jardin", "interact sur un colis le saisit")
	var hole_label: WordLabel = null
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		if exercise.is_ancestor_of(node) and (node as WordLabel).text == "in":
			hole_label = node
	hole_label.gui_input.emit(press)
	await wait_process_frames(2)
	assert_eq(exercise.hole_of("jardin"), "in", "interact sur une case y dépose le colis")


func test_wrong_pigeonhole_bounces_the_parcel_with_a_funny_sound_reads_the_word_and_hints() -> void:
	await _start()
	exercise.take("chapeau")
	spoken.clear()
	await exercise.drop_in(_wrong_hole("chapeau"))
	assert_eq(exercise.hole_of("chapeau"), "", "le colis n'est pas rangé : il revient")
	assert_eq(exercise.held_id, "", "il a rebondi hors de la main")
	assert_true(exercise.waiting_ids().has("chapeau"))
	assert_signal_emitted(exercise, "parcel_bounced")
	assert_eq(exercise.boings, 1, "un « boing » rigolo")
	assert_signal_not_emitted(exercise, "finished", "une erreur ne termine pas l'exercice")
	assert_eq(spoken.size(), 3, "réplique drôle, mot relu, indice")
	assert_has(lines["error"], spoken[0])
	assert_eq(spoken[1], "chapeau", "le mot est relu")
	assert_eq(spoken[2], lines["hint_sound"].replace("{word}", "chapeau"), "l'indice, lu")
	assert_eq(exercise.bubble_text(), spoken[2], "l'indice apparaît")
	assert_true(exercise.syllables_colored("chapeau"), "premier indice : les syllabes colorées")

	exercise.take("chapeau")
	await exercise.drop_in(_wrong_hole("chapeau"))
	assert_eq(exercise.highlighted_hole(), exercise.right_hole_of("chapeau"), "deuxième indice : la bonne case s'éclaire")
	assert_eq(exercise.boings, 2)

	exercise.take("chapeau")
	await exercise.drop_in(exercise.right_hole_of("chapeau"))
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 3)
	assert_eq(result.help_used, ["colored_syllables", "hole_highlight"] as Array[String])


func test_the_boing_is_a_short_soft_sound_never_an_alarm() -> void:
	var boing: AudioStreamWAV = SortMail.make_boing()
	assert_eq(boing.format, AudioStreamWAV.FORMAT_16_BITS)
	assert_eq(boing.data.size(), 2 * int(SortMail.BOING_RATE * SortMail.BOING_S))
	var peak: int = 0
	for i: int in range(0, boing.data.size(), 2):
		peak = maxi(peak, absi(boing.data.decode_s16(i)))
	assert_between(peak, 4000, 20000, "audible mais doux (moins de 62 % du maximum)")


func test_after_the_last_try_the_right_pigeonhole_is_shown_read_and_confirmed_by_the_child() -> void:
	await _start()
	for i: int in 3:
		exercise.take("maison")
		await exercise.drop_in(_wrong_hole("maison"))
	assert_eq(exercise.highlighted_hole(), "on", "la bonne case est montrée")
	assert_eq(exercise.held_id, "maison", "le colis est en main : il reste à le déposer")
	assert_string_contains(spoken[-1], lines["show"].replace("{word}", "maison"), "et lue")
	assert_signal_not_emitted(exercise, "finished")

	await exercise.drop_in(_wrong_hole("maison"))
	assert_eq(exercise.hole_of("maison"), "", "une autre case ne range rien")
	await exercise.drop_in("on")
	assert_eq(exercise.hole_of("maison"), "on", "on termine toujours sur un rangement réussi")
	var result: ExerciseResult = exercise.results()[4]
	assert_false(result.success, "réponse montrée : pas réussi seul")
	assert_has(result.help_used, RetryFlow.ANSWER_SHOWN)


func test_when_every_parcel_is_sorted_the_exercise_finishes_with_results_for_each_word() -> void:
	await _start()
	await _sort_everything_right()
	assert_signal_emitted(exercise, "finished")
	assert_eq(spoken[-1], PostmanName.fill(lines["done"]), "le facteur peut partir en tournée")
	var results: Array[ExerciseResult] = exercise.results()
	assert_eq(results.size(), WORDS.size())
	for result: ExerciseResult in results:
		assert_true(result.success)
		assert_eq(result.attempts, 1)


func test_words_with_no_pigeonhole_never_block_the_round() -> void:
	var items: Array = [
		{"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]},
		{"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]},
		{"id": "cheval", "text": "cheval", "syllables": ["che", "val"]},
		{"id": "jardin", "text": "jardin", "syllables": ["jar", "din"]},
	]
	await _start(items)
	assert_eq(exercise.plan["unplaced"].size(), 1)
	await wait_process_frames(2)
	await _sort_everything_right()
	await wait_process_frames(2)
	assert_signal_emitted(exercise, "finished")
	assert_eq(exercise.results().size(), 4)


func test_syllable_week_uses_the_syllable_instruction() -> void:
	var items: Array = [
		{"id": "lapin", "text": "lapin", "syllables": ["la", "pin"]},
		{"id": "lama", "text": "lama", "syllables": ["la", "ma"]},
		{"id": "bateau", "text": "bateau", "syllables": ["ba", "teau"]},
		{"id": "bavard", "text": "bavard", "syllables": ["ba", "vard"]},
	]
	await _start(items)
	assert_eq(exercise.instruction_text(), lines["intro"])
	assert_eq(exercise.hole_labels().size(), 2)
	exercise.take("lama")
	spoken.clear()
	await exercise.drop_in("ba")
	assert_eq(spoken[2], lines["hint"].replace("{word}", "lama"), "indice de syllabe, pas de son")
