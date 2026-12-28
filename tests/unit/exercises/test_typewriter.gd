extends GutTest
## Le gabarit `typewriter` : le mot dicté s'écrit seul sur la machine à écrire. Consigne et mot lus
## (et relus à volonté) ; une erreur donne réaction, mot relu, indice, nouvel essai ; au dernier
## essai le mot est montré, lu, et l'enfant le recopie ; un résultat par mot.

const SCENE: PackedScene = preload("res://scenes/exercises/typewriter/typewriter.tscn")
const CHAPEAU: Dictionary = {"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]}
const GATEAU: Dictionary = {"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]}
const LINES: Dictionary = {
	"intro": "Écris le mot.",
	"hint": "Écoute bien : {word}.",
	"error": ["Oups, la machine a hoqueté !"],
	"success": ["Bravo !"],
}

var exercise: Typewriter
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	exercise = SCENE.instantiate() as Typewriter
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(exercise)
	watch_signals(exercise)


func _request(items: Array, help_level: int = 0) -> ExerciseRequest:
	return ExerciseRequest.new("typewriter", items, help_level, {"lines": LINES}, 7)


func _start(items: Array = [CHAPEAU], help_level: int = 0) -> void:
	exercise.start(_request(items, help_level))
	await wait_process_frames(1)
	spoken.clear()


func _type(word: String) -> void:
	for i: int in word.length():
		exercise.type_letter(word[i])
	await wait_process_frames(2)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	exercise._unhandled_input(event)


func test_registered_in_the_registry_with_stage_write() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_true(registry.has("typewriter"))
	assert_eq(registry.stages_of("typewriter"), PackedStringArray(["write"]))
	var instance: Exercise = registry.instantiate("typewriter")
	assert_true(instance is Typewriter, "le registre crée le gabarit depuis sa scène")
	instance.free()


func test_instruction_and_dictated_word_are_read_aloud() -> void:
	exercise.start(_request([CHAPEAU]))
	await wait_process_frames(1)
	assert_eq(spoken, ["Écris le mot.", "chapeau"] as Array[String], "la consigne puis le mot dicté")
	assert_eq(exercise.instruction_text(), "Écris le mot.", "la consigne est affichée")
	assert_eq(exercise.paper_text(), "_ _ _ _ _ _ _", "un blanc par lettre, le mot lui-même n'est pas montré")
	var reader: Node = get_tree().root.get_node("ReadAloud")
	assert_eq(reader.last_instruction, "chapeau", "le bouton de lecture rejoue le mot dicté")


func test_default_context_comes_from_the_data() -> void:
	var request := _request([CHAPEAU])
	request.context = null
	exercise.start(request)
	await wait_process_frames(1)
	assert_false(exercise.lines.is_empty(), "les répliques viennent de data/contexts/poste_machine.json")
	assert_eq(spoken.size(), 2)
	assert_eq(spoken[1], "chapeau")


func test_the_dictated_word_can_be_replayed_any_number_of_times() -> void:
	await _start()
	for i: int in 5:
		await exercise.replay()
	assert_eq(spoken, ["chapeau", "chapeau", "chapeau", "chapeau", "chapeau"] as Array[String])
	assert_eq(exercise.results()[0].attempts, 0, "réécouter n'est jamais un essai")
	assert_eq(exercise.results()[0].help_used.size(), 0, "ni une aide")


func test_every_displayed_word_is_readable_by_the_read_aloud_button() -> void:
	await _start()
	var replay: WordLabel = exercise.get_node("%Replay")
	assert_eq(replay.text, Typewriter.REPLAY_LABEL)
	assert_eq(replay.read_text(), "chapeau", "« Réécouter » fait entendre le mot")
	var paper: WordLabel = exercise.get_node("%Paper")
	assert_eq(paper.read_text(), "chapeau", "la feuille aussi")
	for symbol: String in exercise.key_symbols():
		assert_true(exercise.get_node("%Keys").get_children().any(func(n: Node) -> bool: return n is WordLabel and (n as WordLabel).text == symbol))


func test_typing_the_word_returns_one_successful_result() -> void:
	await _start()
	await _type("chapeau")
	assert_signal_emitted(exercise, "finished")
	var results: Array[ExerciseResult] = exercise.results()
	assert_eq(results.size(), 1)
	assert_eq(results[0].item_id, "chapeau")
	assert_true(results[0].success)
	assert_eq(results[0].attempts, 1)
	assert_eq(results[0].help_used.size(), 0)
	assert_true(results[0].duration_s >= 0.0)
	assert_eq(spoken, ["Bravo !"] as Array[String])


func test_one_result_per_word() -> void:
	await _start([CHAPEAU, GATEAU])
	await _type("chapeau")
	assert_signal_not_emitted(exercise, "finished")
	assert_eq(exercise.current_id, "gateau", "le mot suivant est dicté")
	assert_eq(spoken[-1], "gâteau")
	await _type("g")
	exercise.toggle_accents()
	exercise.select(exercise.key_symbols().find("â"))
	_press(&"interact")
	exercise.toggle_accents()
	await _type("teau")
	assert_signal_emitted(exercise, "finished")
	assert_eq(exercise.results().size(), 2)
	assert_true(exercise.results()[1].success)


func test_accents_have_their_own_keyboard() -> void:
	await _start([GATEAU])
	assert_eq(exercise.key_symbols().size(), 26)
	assert_false(exercise.key_symbols().has("â"))
	exercise.toggle_accents()
	assert_true(exercise.accents_mode)
	assert_true(exercise.key_symbols().has("â"))
	exercise.toggle_accents()
	assert_eq(exercise.key_symbols().size(), 26, "le bouton ramène aux lettres")
	await _type("gateau")
	assert_signal_not_emitted(exercise, "finished")
	assert_eq(exercise.hint_text(), "g _ _ _ _ _", "gateau sans accent n'est pas gâteau : indice, on réessaie")


func test_wrong_word_reacts_rereads_hints_and_lets_the_child_try_again() -> void:
	await _start()
	await _type("chapoix")
	assert_eq(spoken, ["Oups, la machine a hoqueté !", "chapeau", "Écoute bien : chapeau."] as Array[String])
	assert_eq(exercise.hint_text(), "c _ _ _ _ _ _", "premier indice : la première lettre")
	assert_eq(exercise.typed, "", "la feuille est vide, on réessaie")
	assert_signal_not_emitted(exercise, "finished")
	await _type("chapeau")
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 2)
	assert_eq(result.help_used, ["first_letter"] as Array[String])


func test_second_hint_gives_more_letters() -> void:
	await _start()
	await _type("chapoix")
	await _type("chapoix")
	assert_eq(exercise.hint_text(), "c h a p e _ _", "les lettres justes et la suivante")
	assert_eq(exercise.results()[0].help_used, ["first_letter", "more_letters"] as Array[String])


func test_help_level_gives_the_first_letter_from_the_start() -> void:
	await _start([CHAPEAU], Typewriter.FIRST_LETTER_FROM_HELP)
	assert_eq(exercise.hint_text(), "c _ _ _ _ _ _")
	assert_eq(exercise.results()[0].help_used.size(), 0, "l'aide de départ n'est pas un indice d'erreur")


func test_last_try_shows_reads_and_waits_for_the_child_to_copy_the_word() -> void:
	await _start()
	for i: int in 3:
		await _type("chapoix")
	assert_eq(exercise.model_text(), "chapeau", "le mot est montré")
	assert_eq(spoken[-1], "chapeau", "et lu")
	assert_signal_not_emitted(exercise, "finished")
	await _type("chapoix")
	assert_eq(exercise.typed, "", "une recopie ratée se recommence, sans essai de plus")
	assert_signal_not_emitted(exercise, "finished")
	await _type("chapeau")
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success, "réponse montrée : pas réussi seul")
	assert_eq(result.attempts, 3)
	assert_true(result.help_used.has(RetryFlow.ANSWER_SHOWN))


func test_cancel_erases_the_last_letter_without_counting_an_attempt() -> void:
	await _start()
	await _type("chx")
	_press(&"cancel")
	assert_eq(exercise.typed, "ch")
	assert_eq(exercise.paper_text(), "c h _ _ _ _ _")
	await _type("apeau")
	assert_true(exercise.results()[0].success)
	assert_eq(exercise.results()[0].attempts, 1)


func test_stick_and_interact_type_the_highlighted_key() -> void:
	await _start()
	exercise.select(TypewriterLogic.LETTERS.find("c"))
	assert_eq(exercise.selected_symbol(), "c")
	_press(&"interact")
	assert_eq(exercise.typed, "c")


func test_stick_moves_the_highlight_one_key_then_repeats_while_held() -> void:
	await _start()
	exercise._push_stick(Vector2i.RIGHT, 0.0)
	assert_eq(exercise.selected_symbol(), "b", "une poussée, un cran")
	exercise._push_stick(Vector2i.RIGHT, 0.1)
	assert_eq(exercise.selected_symbol(), "b", "tenu : pas de deuxième cran avant la répétition")
	exercise._push_stick(Vector2i.RIGHT, Typewriter.STICK_REPEAT_SECONDS)
	assert_eq(exercise.selected_symbol(), "c", "tenu assez longtemps : le cran se répète")
	exercise._push_stick(Vector2i.ZERO, 0.0)
	exercise._push_stick(Vector2i.DOWN, 0.0)
	assert_eq(exercise.selected_symbol(), TypewriterLogic.LETTERS[2 + Typewriter.KEY_COLUMNS], "bas : la touche de la ligne dessous")


func test_the_highlighted_key_is_the_only_one_marked() -> void:
	await _start()
	exercise.select(5)
	var marked: Array = exercise.key_labels().filter(func(key: WordLabel) -> bool: return key.self_modulate != Color.WHITE)
	assert_eq(marked.size(), 1)
	assert_eq(marked[0].text, TypewriterLogic.LETTERS[5])


func test_keyboard_arrows_move_the_highlight_one_key() -> void:
	await _start()
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_RIGHT
	exercise._unhandled_input(key)
	assert_eq(exercise.selected_symbol(), "b")
	key.physical_keycode = KEY_LEFT
	exercise._unhandled_input(key)
	exercise._unhandled_input(key)
	assert_eq(exercise.selected_symbol(), "z", "le clavier boucle")
	key.physical_keycode = KEY_DOWN
	exercise._unhandled_input(key)
	assert_true(exercise.cursor_on_buttons, "bas depuis z : la rangée des boutons, sous le clavier")
	exercise._unhandled_input(key)
	assert_true(exercise.cursor_on_buttons, "on ne descend pas plus bas")
	key.physical_keycode = KEY_UP
	exercise._unhandled_input(key)
	assert_false(exercise.cursor_on_buttons, "haut : on remonte aux touches")
	assert_eq(exercise.selected_symbol(), "z", "sur la touche d'où l'on était descendu")


func test_letters_are_ignored_once_the_word_is_full_and_between_words() -> void:
	await _start()
	assert_false(exercise.type_letter("ab"), "un seul caractère à la fois")
	await _type("chapeau")
	assert_false(exercise.type_letter("x"), "plus de mot en cours")


# --- La lettre de la grande livraison (#71) ---

const IL_FAUT: Dictionary = {"id": "il_faut", "text": "il faut", "syllables": ["il", "faut"]}


func _letter_request(items: Array) -> ExerciseRequest:
	var letter: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters/lettre.json"))
	var context := {"lines": LINES, "letter": LetterBuilder.sentences(letter, items), "done": letter["done"]}
	return ExerciseRequest.new("typewriter", items, 0, context, 7)


func _start_letter(items: Array) -> void:
	exercise.start(_letter_request(items))
	await wait_process_frames(1)
	spoken.clear()


func test_the_letter_shows_blanks_then_each_written_word_in_place() -> void:
	await _start_letter([CHAPEAU, GATEAU])
	assert_string_contains(exercise.letter_text(), "Cher facteur, ce matin, j'ai appris le mot")
	assert_string_contains(exercise.letter_text(), "j'ai appris le mot _ _ _ _ _ _ _.", "le mot en cours est un blanc par lettre")
	assert_false(exercise.letter_text().contains("chapeau"), "la réponse n'est jamais montrée d'avance")
	await _type("cha")
	assert_string_contains(exercise.letter_text(), "c h a _ _ _ _")
	await _type("peau")
	assert_string_contains(exercise.letter_text(), "j'ai appris le mot chapeau.", "le mot écrit prend sa place")
	assert_false(exercise.letter_text().contains("gâteau"), "le mot suivant n'est pas encore écrit")


func test_every_word_can_be_heard_again_while_writing_the_letter() -> void:
	await _start_letter([CHAPEAU, GATEAU])
	await _type("chapeau")
	spoken.clear()
	await exercise.replay()
	await exercise.replay()
	assert_eq(spoken, ["gâteau", "gâteau"] as Array[String], "le mot en cours se réécoute à volonté")
	assert_eq(exercise.get_node("%Replay").read_text(), "gâteau")


func test_the_finished_letter_is_shown_and_read_aloud_sentence_by_sentence() -> void:
	await _start_letter([CHAPEAU, GATEAU])
	await _type("chapeau")
	await _type("g")
	exercise.toggle_accents()
	exercise.select(exercise.key_symbols().find("â"))
	_press(&"interact")
	exercise.toggle_accents()
	spoken.clear()
	await _type("teau")
	await wait_process_frames(2)
	assert_signal_emitted(exercise, "finished")
	assert_string_contains(exercise.letter_text(), "Merci, facteur, pour le mot gâteau !")
	assert_string_contains(exercise.letter_text(), "chapeau")
	assert_true(spoken.has("Ta lettre est écrite. Écoute-la."))
	assert_true(spoken.has("Cher facteur, ce matin, j'ai appris le mot chapeau."), "la lettre finie est lue")
	assert_eq(spoken[-1], "Merci, facteur, pour le mot gâteau !")
	for label: WordLabel in exercise.sentence_labels():
		assert_eq(label.read_text(), label.text, "le bouton de lecture lit chaque phrase de la lettre")


func test_only_the_sentence_being_typed_is_highlighted_the_others_are_quiet() -> void:
	await _start_letter([CHAPEAU, GATEAU])
	var labels: Array[WordLabel] = exercise.sentence_labels()
	assert_eq(labels.size(), 2)
	assert_eq(labels[0].modulate, Color.WHITE, "la phrase du mot en cours est pleine")
	assert_ne(labels[0].self_modulate, Color.WHITE, "et mise en avant")
	assert_eq(labels[1].modulate, Typewriter.QUIET_SENTENCE, "l'autre est lisible mais discrète")
	assert_gt(labels[1].modulate.a, 0.4, "assez pour rester lisible")
	assert_eq(labels[1].self_modulate, Color.WHITE)
	await _type("chapeau")
	assert_eq(labels[0].modulate, Typewriter.QUIET_SENTENCE, "le mot écrit, sa phrase s'efface")
	assert_eq(labels[1].modulate, Color.WHITE, "la phrase suivante passe en avant")


func test_in_a_round_the_letter_and_the_keys_keep_the_normal_label_size_on_a_page_that_fits() -> void:
	var screen := Control.new()
	screen.size = get_viewport().get_visible_rect().size
	add_child_autofree(screen)
	var host := Control.new()
	screen.add_child(host)
	ExerciseFrame.anchor_to(host, ExerciseFrame.LETTER_PAGE)
	var reference: WordLabel = (load("res://scenes/ui/word_label.tscn") as PackedScene).instantiate() as WordLabel
	add_child_autofree(reference)
	var opened: Typewriter = SCENE.instantiate() as Typewriter
	opened.speaker = func(_text: String) -> void: pass
	host.add_child(opened)
	var week: Array = [CHAPEAU, GATEAU, IL_FAUT]
	opened.start(_letter_request(week))
	await wait_process_frames(3)
	var page := Rect2(host.global_position, host.size)
	var normal: float = reference.font_size()
	for label: WordLabel in opened.sentence_labels():
		assert_almost_eq(label.font_size() * label.get_global_transform().get_scale().x, normal, 0.01, "phrase : %s" % label.text)
		assert_true(page.encloses(label.get_global_rect()), "phrase dans la page : %s" % label.text)
	for accents: bool in [false, true]:
		if opened.accents_mode != accents:
			opened.toggle_accents()
			await wait_process_frames(2)
		for key: WordLabel in opened.key_labels():
			var pointed_lift: float = PointedChoices.POINTED_SCALE if PointedChoices.is_pointed(key) else 1.0
			assert_almost_eq(key.font_size() * key.get_global_transform().get_scale().x, normal * pointed_lift, 0.01, "touche %s" % key.text)
			assert_gte(key.size.x, Typewriter.KEY_SIZE.x, "touche %s assez large" % key.text)
			assert_gte(key.size.y, Typewriter.KEY_SIZE.y, "touche %s assez haute" % key.text)
			assert_true(page.encloses(key.get_global_rect()), "touche dans la page : %s" % key.text)
	for side: String in ["Instruction", "Replay", "AccentsButton", "Erase"]:
		var shown: WordLabel = opened.get_node("%" + side) as WordLabel
		assert_almost_eq(shown.font_size() * shown.get_global_transform().get_scale().x, normal, 0.01, side)
		assert_true(page.encloses(shown.get_global_rect()), "%s dans la page" % side)


func test_answering_every_word_through_the_exercise_writes_the_whole_letter() -> void:
	var week: Array = [CHAPEAU, GATEAU, IL_FAUT]
	await _start_letter(week)
	for word: Dictionary in week:
		await exercise.answer(str(word["id"]), true)
	assert_signal_emitted(exercise, "finished")
	for word: Dictionary in week:
		assert_string_contains(exercise.letter_text(), str(word["text"]))


func test_no_two_keys_overlap_on_either_keyboard() -> void:
	await _start_letter([CHAPEAU, GATEAU])
	await wait_process_frames(2)
	for accents: bool in [false, true]:
		if exercise.accents_mode != accents:
			exercise.toggle_accents()
			await wait_process_frames(2)
		var keys: Array[WordLabel] = exercise.key_labels()
		for a: int in keys.size():
			for b: int in range(a + 1, keys.size()):
				assert_false(keys[a].get_global_rect().intersects(keys[b].get_global_rect()), "« %s » et « %s » se chevauchent" % [keys[a].text, keys[b].text])


func test_a_shown_answer_leaves_a_blank_until_the_child_copies_it() -> void:
	await _start_letter([CHAPEAU])
	for i: int in 3:
		await _type("chapoix")
	assert_false(exercise.letter_text().contains("chapeau"), "montré sur le modèle, pas encore dans la lettre")
	await _type("chapeau")
	assert_string_contains(exercise.letter_text(), "chapeau")
	assert_false(exercise.results()[0].success)


func test_a_two_word_item_takes_its_space_alone() -> void:
	await _start_letter([IL_FAUT])
	await _type("il")
	assert_eq(exercise.typed, "il ", "pas de touche espace sur le clavier")
	_press(&"cancel")
	assert_eq(exercise.typed, "i", "effacer reprend la lettre d'avant l'espace")
	await _type("l")
	await _type("faut")
	assert_signal_emitted(exercise, "finished")
	assert_true(exercise.results()[0].success)


func test_without_a_letter_nothing_changes() -> void:
	await _start([CHAPEAU])
	assert_eq(exercise.letter_text(), "")
