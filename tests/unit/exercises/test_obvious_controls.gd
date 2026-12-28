extends GutTest
## #372 : dans les exercices où l'enfant construit ou tape un mot (fix_label, syllable_typewriter,
## tricky_part, letter_stamps, typewriter), ce qu'il vise se voit sans doute possible, rien ne bouge
## quand il tape, efface, se trompe, reçoit un indice ou réussit, et une sauvegarde neuve se termine à
## la souris seule comme au clavier ou à la manette seuls. Le modèle : test_sort_mail.gd.

const FIX_LABEL: PackedScene = preload("res://scenes/exercises/fix_label/fix_label.tscn")
const SYLLABLE_TYPEWRITER: PackedScene = preload("res://scenes/exercises/syllable_typewriter/syllable_typewriter.tscn")
const TYPEWRITER: PackedScene = preload("res://scenes/exercises/typewriter/typewriter.tscn")
const CHAPEAU: Dictionary = {
	"id": "chapeau", "text": "chapeau", "display": "le chapeau",
	"syllables": ["cha", "peau"], "distractors": ["chapo", "chapaux"],
}
const GATEAU: Dictionary = {"id": "gateau", "text": "gâteau", "display": "le gâteau", "syllables": ["gâ", "teau"]}

var spoken: Array[String] = []


func _silent(text: String) -> void:
	spoken.append(text)


# --- Les gestes de l'enfant ---


func _click(control: Control) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	control.gui_input.emit(press)


func _interact_on_focus(owner_node: Node) -> void:
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	var focused: Control = owner_node.get_viewport().gui_get_focus_owner()
	focused.gui_input.emit(press)
	await wait_process_frames(3)


func _label_with_text(container: Node, text: String) -> WordLabel:
	for child: Node in container.get_children():
		if child is WordLabel and (child as WordLabel).text == text and not child.is_queued_for_deletion():
			return child as WordLabel
	return null


# --- Les cadres, avant et après ---


func _layout_rect(control: Control) -> Rect2:
	return Rect2(control.get_global_transform() * (control.size / 2.0) - control.size / 2.0, control.size)


func _rects(frames: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in frames:
		out[key] = _layout_rect(frames[key] as Control)
	return out


func _moved(before: Dictionary, after: Dictionary) -> Array[String]:
	var moved: Array[String] = []
	for key: String in before:
		if not after.has(key) or after[key] != before[key]:
			moved.append("%s %s -> %s" % [key, before[key], after.get(key)])
	return moved


func _children_frames(frames: Dictionary, container: Node, prefix: String) -> void:
	var children: Array[Node] = container.get_children()
	for i: int in children.size():
		frames["%s %d" % [prefix, i]] = children[i]


func _assert_framed_and_lifted(label: Control) -> void:
	var style: StyleBoxFlat = label.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_gte(style.border_width_left, PointedChoices.POINTED_BORDER, "un gros cadre")
	assert_eq(style.border_color, Palette.TERRACOTTA)
	assert_gt(label.scale.x, 1.05, "un peu plus grand")
	assert_true(PointedChoices.is_pointed(label), "et c'est lui que lit le bouton de lecture")


func _assert_choice_framed(label: Control) -> void:
	var style: StyleBoxFlat = label.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_gte(style.border_width_left, PointedChoices.POINTED_BORDER, "un gros cadre")
	assert_eq(style.border_color, Palette.TERRACOTTA)
	assert_eq(label.z_index, 1, "au-dessus de ses voisins")


func _assert_choice_plain(label: Control) -> void:
	assert_eq(label.z_index, 0, "plus visé, il rejoint ses voisins")


func _assert_plain(label: Control) -> void:
	assert_eq(label.scale, Vector2.ONE, "plus visé, il reprend sa taille")
	assert_false(PointedChoices.is_pointed(label))


# --- fix_label ---


func _open_fix_label(items: Array) -> FixLabel:
	var scene := FIX_LABEL.instantiate() as FixLabel
	scene.speaker = _silent
	add_child_autofree(scene)
	watch_signals(scene)
	scene.start(ExerciseRequest.new(FixLabel.TEMPLATE_ID, items, 0, null, 1))
	await wait_process_frames(3)
	return scene


func _fix_label_frames(scene: FixLabel) -> Dictionary:
	var frames: Dictionary = {
		"instruction": scene.get_node("%Instruction"),
		"bubble": scene.get_node("%Bubble").get_parent(),
		"parcel": scene.get_node("%Parcel"),
	}
	_children_frames(frames, scene.get_node("%Slots"), "slot")
	_children_frames(frames, scene.get_node("%Pieces"), "piece")
	return frames


func test_fix_label_points_a_piece_with_a_thick_frame_and_reads_it() -> void:
	var scene: FixLabel = await _open_fix_label([CHAPEAU])
	var first: WordLabel = scene.focused_label()
	_assert_framed_and_lifted(first)
	assert_eq(get_node("/root/ReadAloud").pick_target(), first)
	scene.move_cursor(Vector2i.RIGHT)
	_assert_plain(first)
	_assert_framed_and_lifted(scene.focused_label())
	var other: WordLabel = _label_with_text(scene.get_node("%Pieces"), scene.piece_texts()[-1])
	other.mouse_entered.emit()
	_assert_framed_and_lifted(other)
	other.mouse_exited.emit()


func test_fix_label_placing_a_piece_moves_nothing() -> void:
	var scene: FixLabel = await _open_fix_label([CHAPEAU])
	var frames: Dictionary = _fix_label_frames(scene)
	var before: Dictionary = _rects(frames)
	_click(_label_with_text(scene.get_node("%Pieces"), "peau"))
	await wait_process_frames(3)
	assert_eq(scene.slot_texts()[0], "peau", "le morceau est posé")
	assert_eq(_moved(before, _rects(_fix_label_frames(scene))), [], "ni les cases, ni les morceaux restants ne bougent")


func test_fix_label_a_wrong_answer_and_its_hint_move_nothing() -> void:
	var scene: FixLabel = await _open_fix_label([CHAPEAU])
	var before: Dictionary = _rects(_fix_label_frames(scene))
	_click(_label_with_text(scene.get_node("%Pieces"), "peau"))
	await wait_process_frames(2)
	await scene.answer("chapeau", false)
	await wait_process_frames(3)
	assert_ne(scene.bubble_text(), "", "la réaction de l'habitant est affichée")
	assert_eq(_moved(before, _rects(_fix_label_frames(scene))), [], "ni la bulle, ni l'indice ne déplacent rien")


func test_fix_label_a_fresh_save_finishes_with_the_mouse_alone() -> void:
	var scene := FIX_LABEL.instantiate() as FixLabel
	scene.speaker = _silent
	add_child_autofree(scene)
	watch_signals(scene)
	scene.start(SampleWeek.request_for(FixLabel.TEMPLATE_ID, 3))
	await wait_process_frames(3)
	for item: int in 3:
		for syllable: String in scene.puzzle().syllables.duplicate():
			var piece: WordLabel = _label_with_text(scene.get_node("%Pieces"), syllable)
			assert_not_null(piece, "le morceau « %s » est cliquable" % syllable)
			_click(piece)
			await wait_process_frames(4)
	assert_signal_emitted(scene, "finished")


func _push_stick(scene: FixLabel, value: float) -> void:
	for step: float in [value, value * 0.8, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_X
		event.axis_value = step
		scene._input(event)


func test_fix_label_a_fresh_save_finishes_with_the_pad_alone() -> void:
	var scene := FIX_LABEL.instantiate() as FixLabel
	scene.speaker = _silent
	add_child_autofree(scene)
	watch_signals(scene)
	scene.start(SampleWeek.request_for(FixLabel.TEMPLATE_ID, 3))
	await wait_process_frames(3)
	for item: int in 3:
		for syllable: String in scene.puzzle().syllables.duplicate():
			var index: int = scene.piece_texts().find(syllable)
			assert_gte(index, 0, "le morceau « %s » est proposé" % syllable)
			for step: int in scene.piece_texts().size():
				_push_stick(scene, -1.0)
			for step: int in index:
				_push_stick(scene, 1.0)
			var press := InputEventJoypadButton.new()
			press.button_index = JOY_BUTTON_A
			press.pressed = true
			scene._input(press)
			await wait_process_frames(4)
	assert_signal_emitted(scene, "finished")


# --- syllable_typewriter ---


func _open_syllable_typewriter(request: ExerciseRequest) -> SyllableTypewriter:
	var scene := SYLLABLE_TYPEWRITER.instantiate() as SyllableTypewriter
	scene.speaker = _silent
	add_child_autofree(scene)
	watch_signals(scene)
	scene.start(request)
	await wait_process_frames(3)
	return scene


func _syllable_typewriter_frames(scene: SyllableTypewriter) -> Dictionary:
	var frames: Dictionary = {
		"instruction": scene.get_node("%Instruction"),
		"bubble": scene.get_node("%Bubble").get_parent(),
		"letter": scene.get_node("%Letter"),
		"blank": scene.get_node("%Blank"),
		"listen": scene.get_node("%Listen"),
	}
	_children_frames(frames, scene.get_node("%Chips"), "chip")
	return frames


func test_syllable_typewriter_points_a_chip_with_a_thick_frame_and_reads_it() -> void:
	var scene: SyllableTypewriter = await _open_syllable_typewriter(ExerciseRequest.new("syllable_typewriter", [GATEAU], 0, null, 1))
	var first: WordLabel = scene.focused_label()
	_assert_framed_and_lifted(first)
	assert_eq(get_node("/root/ReadAloud").pick_target(), first)
	scene.move_cursor(Vector2i.RIGHT)
	_assert_plain(first)


func test_syllable_typewriter_typing_a_wrong_chip_a_hint_and_a_good_chip_move_nothing() -> void:
	var scene: SyllableTypewriter = await _open_syllable_typewriter(ExerciseRequest.new("syllable_typewriter", [GATEAU], 0, null, 1))
	var before: Dictionary = _rects(_syllable_typewriter_frames(scene))
	await scene.answer("gateau", false)
	await wait_process_frames(3)
	assert_eq(_moved(before, _rects(_syllable_typewriter_frames(scene))), [], "une erreur et son indice ne bougent rien")
	var good: WordLabel = _label_with_text(scene.get_node("%Chips"), scene.puzzle().expected())
	_click(good)
	await wait_process_frames(4)
	assert_eq(_moved(before, _rects(_syllable_typewriter_frames(scene))), [], "une bonne puce non plus : le mot s'écrit à sa place")


func test_syllable_typewriter_a_fresh_save_finishes_with_the_mouse_alone() -> void:
	var scene: SyllableTypewriter = await _open_syllable_typewriter(SampleWeek.request_for("syllable_typewriter", 3))
	for turn: int in 30:
		if scene.is_finished():
			break
		var chip: WordLabel = _label_with_text(scene.get_node("%Chips"), scene.puzzle().expected())
		assert_not_null(chip, "la bonne puce est cliquable")
		_click(chip)
		await wait_process_frames(4)
	assert_signal_emitted(scene, "finished")


func test_syllable_typewriter_a_fresh_save_finishes_with_the_pad_alone() -> void:
	var scene: SyllableTypewriter = await _open_syllable_typewriter(SampleWeek.request_for("syllable_typewriter", 3))
	for turn: int in 30:
		if scene.is_finished():
			break
		var index: int = scene.chip_texts().find(scene.puzzle().expected())
		assert_gte(index, 0, "la bonne puce est proposée")
		for step: int in scene.chip_texts().size():
			scene.move_cursor(Vector2i.LEFT)
		for step: int in index:
			scene.move_cursor(Vector2i.RIGHT)
		var press := InputEventAction.new()
		press.action = &"interact"
		press.pressed = true
		scene._input(press)
		await wait_process_frames(4)
	assert_signal_emitted(scene, "finished")


# --- tricky_part et letter_stamps (le socle SpellingChoice) ---


func _open_spelling(template: String, request: ExerciseRequest = null) -> SpellingChoice:
	var scene: SpellingChoice = ExerciseRegistry.create_default().instantiate(template) as SpellingChoice
	scene.speaker = _silent
	add_child_autofree(scene)
	watch_signals(scene)
	scene.start(request if request != null else ExerciseRequest.new(template, [CHAPEAU], 0, null, 4))
	await wait_process_frames(3)
	return scene


func _spelling_frames(scene: SpellingChoice) -> Dictionary:
	var frames: Dictionary = {
		"bubble": scene.get_node("%Bubble").get_parent(),
		"prompt": scene.get_node("%Prompt"),
		"prompt slot": scene.get_node("%Prompt").get_parent(),
		"hint": scene.get_node("%Hint").get_parent(),
	}
	_children_frames(frames, scene.get_node("%Choices"), "choice")
	return frames


func _choice_labels(scene: SpellingChoice) -> Node:
	return scene.get_node("%Choices")


func _next_wanted(scene: SpellingChoice) -> String:
	if scene is LetterStamps:
		return (scene as LetterStamps).next_letter()
	return str(scene.question["answer"])


func test_spelling_points_a_choice_with_a_thick_frame_and_reads_it() -> void:
	for template: String in ["tricky_part", "letter_stamps"]:
		var scene: SpellingChoice = await _open_spelling(template)
		var first: Control = scene.get_viewport().gui_get_focus_owner()
		assert_not_null(first, "%s : un choix est déjà visé" % template)
		_assert_choice_framed(first)
		assert_eq(get_node("/root/ReadAloud").pick_target(), first)
		var other: Control = first.find_next_valid_focus()
		other.grab_focus()
		_assert_choice_plain(first)
		_assert_choice_framed(other)
		other.mouse_entered.emit()
		_assert_choice_framed(other)


func test_tricky_part_a_wrong_choice_a_hint_and_a_success_move_nothing() -> void:
	var scene: SpellingChoice = await _open_spelling("tricky_part")
	var before: Dictionary = _rects(_spelling_frames(scene))
	var answer: String = str(scene.question["answer"])
	var wrong: String = ""
	for text: String in scene.choice_texts():
		if text != answer:
			wrong = text
	await scene.choose(wrong)
	await wait_process_frames(3)
	assert_ne(scene.bubble_text(), "", "la réaction est affichée")
	assert_eq(_moved(before, _rects(_spelling_frames(scene))), [], "une erreur et son indice ne bougent rien")
	await scene.choose(wrong)
	await wait_process_frames(3)
	assert_eq(_moved(before, _rects(_spelling_frames(scene))), [], "un choix retiré laisse sa place vide")
	await scene.choose(answer)
	await wait_process_frames(3)
	assert_eq(_moved(before, _rects(_spelling_frames(scene))), [], "le mot trouvé s'écrit dans son cadre")


func test_letter_stamps_stamping_and_a_wrong_stamp_move_nothing() -> void:
	var scene: LetterStamps = await _open_spelling("letter_stamps") as LetterStamps
	var before: Dictionary = _rects(_spelling_frames(scene))
	var wrong: String = ""
	for text: String in scene.choice_texts():
		if text != scene.next_letter():
			wrong = text
	await scene.choose(wrong)
	await wait_process_frames(3)
	assert_eq(_moved(before, _rects(_spelling_frames(scene))), [], "un tampon refusé ne bouge rien")
	while scene.next_letter() != "":
		await scene.choose(scene.next_letter())
		await wait_process_frames(3)
		assert_eq(_moved(before, _rects(_spelling_frames(scene))), [], "chaque lettre tamponnée reste dans le bordereau")


func test_spelling_a_fresh_save_finishes_with_the_mouse_alone() -> void:
	for template: String in ["tricky_part", "letter_stamps"]:
		var scene: SpellingChoice = await _open_spelling(template, SampleWeek.request_for(template, 3))
		for turn: int in 80:
			if scene.is_finished():
				break
			var wanted: String = _next_wanted(scene)
			var choice: WordLabel = _label_with_text(_choice_labels(scene), wanted)
			assert_not_null(choice, "%s : « %s » est cliquable" % [template, wanted])
			_click(choice)
			await wait_process_frames(4)
		assert_signal_emitted(scene, "finished", template)


func test_spelling_a_fresh_save_finishes_with_the_keyboard_or_pad_alone() -> void:
	for template: String in ["tricky_part", "letter_stamps"]:
		var scene: SpellingChoice = await _open_spelling(template, SampleWeek.request_for(template, 3))
		for turn: int in 80:
			if scene.is_finished():
				break
			var wanted: String = _next_wanted(scene)
			var tries: int = 0
			while (scene.get_viewport().gui_get_focus_owner() as WordLabel).text != wanted and tries < 30:
				scene.get_viewport().gui_get_focus_owner().find_next_valid_focus().grab_focus()
				tries += 1
			await _interact_on_focus(scene)
		assert_signal_emitted(scene, "finished", template)


# --- typewriter ---


func _open_typewriter(items: Array) -> Typewriter:
	var scene := TYPEWRITER.instantiate() as Typewriter
	scene.speaker = _silent
	add_child_autofree(scene)
	watch_signals(scene)
	scene.start(ExerciseRequest.new("typewriter", items, 0, null, 7))
	await wait_process_frames(3)
	return scene


func _typewriter_frames(scene: Typewriter) -> Dictionary:
	var frames: Dictionary = {
		"instruction": scene.get_node("%Instruction"),
		"paper": scene.get_node("%Paper"),
		"hint": scene.get_node("%Hint").get_parent(),
		"model": scene.get_node("%Model").get_parent(),
		"bubble": scene.get_node("%Bubble").get_parent(),
		"replay": scene.get_node("%Replay"),
		"accents": scene.get_node("%AccentsButton"),
		"erase": scene.get_node("%Erase"),
	}
	_children_frames(frames, scene.get_node("%Keys"), "key")
	return frames


func _type(scene: Typewriter, word: String) -> void:
	for i: int in word.length():
		scene.type_letter(word[i])
	await wait_process_frames(3)


func test_typewriter_the_selected_key_is_framed_lifted_and_read() -> void:
	var scene: Typewriter = await _open_typewriter([CHAPEAU])
	scene.select(2)
	var key: WordLabel = scene.key_labels()[2]
	_assert_framed_and_lifted(key)
	assert_eq(get_node("/root/ReadAloud").pick_target(), key)
	scene.select(3)
	_assert_plain(key)
	scene.select(scene.key_labels().size() - 1)
	scene.move_cursor(Vector2i.DOWN)
	assert_true(scene.cursor_on_buttons, "sous le clavier, les trois boutons s'atteignent aussi")
	var accents: WordLabel = scene.get_node("%AccentsButton")
	_assert_framed_and_lifted(accents)
	_assert_plain(scene.key_labels()[-1])
	scene.move_cursor(Vector2i.RIGHT)
	_assert_framed_and_lifted(scene.get_node("%Erase"))
	_assert_plain(accents)


func test_typewriter_typing_erasing_a_wrong_word_and_its_hint_move_nothing() -> void:
	var scene: Typewriter = await _open_typewriter([CHAPEAU])
	var before: Dictionary = _rects(_typewriter_frames(scene))
	await _type(scene, "chap")
	assert_eq(_moved(before, _rects(_typewriter_frames(scene))), [], "taper ne bouge rien")
	scene.erase()
	scene.erase()
	await wait_process_frames(2)
	assert_eq(_moved(before, _rects(_typewriter_frames(scene))), [], "effacer non plus")
	for failure: int in 3:
		await _type(scene, "chapoix")
		await wait_process_frames(3)
		assert_eq(_moved(before, _rects(_typewriter_frames(scene))), [], "une erreur, son indice et le modèle ne bougent rien (essai %d)" % (failure + 1))
	await _type(scene, "chapeau")
	await wait_process_frames(3)
	assert_eq(_moved(before, _rects(_typewriter_frames(scene))), [], "un mot réussi non plus")


func test_typewriter_a_fresh_save_finishes_with_the_mouse_alone() -> void:
	var scene: Typewriter = await _open_typewriter(SampleWeek.request_for("typewriter", 3).items)
	for word: Dictionary in SampleWeek.words().slice(0, 3):
		for letter: String in str(word["text"]):
			if TypewriterLogic.ACCENTS.has(letter) != scene.accents_mode:
				_click(scene.get_node("%AccentsButton"))
				await wait_process_frames(2)
			_click(_label_with_text(scene.get_node("%Keys"), letter))
		await wait_process_frames(6)
	assert_signal_emitted(scene, "finished")


func _arrow(scene: Typewriter, keycode: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = keycode
	scene._unhandled_input(key)


func _interact(scene: Typewriter) -> void:
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	scene._unhandled_input(press)


func _go_to_the_accents_button(scene: Typewriter) -> void:
	while not scene.cursor_on_buttons:
		_arrow(scene, KEY_DOWN)
	while scene.button_index != 1:
		_arrow(scene, KEY_RIGHT if scene.button_index < 1 else KEY_LEFT)


func test_typewriter_a_fresh_save_finishes_with_the_keyboard_or_pad_alone() -> void:
	var scene: Typewriter = await _open_typewriter(SampleWeek.request_for("typewriter", 3).items)
	for word: Dictionary in SampleWeek.words().slice(0, 3):
		for letter: String in str(word["text"]):
			if TypewriterLogic.ACCENTS.has(letter) != scene.accents_mode:
				_go_to_the_accents_button(scene)
				_interact(scene)
				await wait_process_frames(2)
			assert_false(scene.cursor_on_buttons)
			var keys: PackedStringArray = scene.key_symbols()
			for step: int in posmod(keys.find(letter) - scene.selected, keys.size()):
				_arrow(scene, KEY_RIGHT)
			_interact(scene)
		await wait_process_frames(6)
	assert_signal_emitted(scene, "finished")
