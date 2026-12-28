extends GutTest
## #261 : aucun texte n'est coupé par le bord de l'écran, en 1280×720 comme en 1920×1080. Une
## phrase longue passe à la ligne dans son étiquette blanche ; le clavier de la machine à écrire
## reste entier à l'écran. Si un test rougit : la scène pose un WordLabel trop large pour son
## emplacement, donne-lui un `max_width` (voir `Typewriter._leave_room_for_the_keys`).

const ROUND_RETURN: PackedScene = preload("res://scenes/ui/round_return.tscn")
const TYPEWRITER: PackedScene = preload("res://scenes/exercises/typewriter/typewriter.tscn")
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"

var _window_before: Vector2i


func before_all() -> void:
	_window_before = get_tree().root.size


func after_all() -> void:
	get_tree().root.size = _window_before


func _lines() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]


func _use_window(window: Vector2i) -> void:
	get_tree().root.size = window
	await wait_process_frames(3)


func _assert_on_screen(control: Control, what: String) -> void:
	var screen: Rect2 = control.get_viewport().get_visible_rect()
	var rect: Rect2 = control.get_global_rect()
	assert_true(screen.encloses(rect), "%s tient à l'écran (%s dans %s)" % [what, rect, screen])


func _assert_every_label_on_screen(scene: Node, where: String) -> void:
	for node: Node in scene.find_children("*", "WordLabel", true, false):
		var label: WordLabel = node as WordLabel
		if label.is_visible_in_tree() and label.text != "":
			_assert_on_screen(label, "%s : « %s »" % [where, label.text])


func _lines_of(label: WordLabel) -> int:
	return (label.get_node(^"Text") as Label).get_line_count()


func test_the_free_play_line_wraps_inside_its_label() -> void:
	var lines: Dictionary = _lines()
	var free_play: String = "%s Va voir la boulangerie ! %s" % [lines["free"], lines["map_intro"].replace("{interact}", "Espace")]
	for window: Vector2i in WINDOWS:
		var hud := VBoxContainer.new()
		hud.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child_autofree(hud)
		var instruction: WordLabel = WORD_LABEL.instantiate() as WordLabel
		instruction.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		hud.add_child(instruction)
		instruction.text = free_play
		await _use_window(window)
		_assert_on_screen(instruction, "la consigne du temps libre en %s" % window)
		assert_gt(_lines_of(instruction), 1, "elle passe à la ligne en %s" % window)
		assert_true(instruction.get_global_rect().encloses((instruction.get_node(^"Text") as Control).get_global_rect()), "dans son étiquette blanche")


func test_a_short_line_keeps_its_width_on_one_line() -> void:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	add_child_autofree(label)
	label.text = "Continuer"
	await _use_window(WINDOWS[0])
	assert_eq(_lines_of(label), 1)
	assert_lt(label.get_combined_minimum_size().x, 400.0, "l'étiquette reste à la taille du mot")


func test_the_return_screen_after_the_big_delivery_fits_the_screen() -> void:
	for window: Vector2i in WINDOWS:
		var screen: RoundReturn = ROUND_RETURN.instantiate() as RoundReturn
		screen.speaker = func(_text: String) -> void: pass
		add_child_autofree(screen)
		var summary: Dictionary = {
			"stamps": 3, "errors": 0,
			"reward": {"id": "timbre_moulin", "kind": "stamp", "text": "un timbre du moulin"},
			"notable": {"id": "casquette_doree", "text": "une casquette dorée de facteur"},
		}
		screen.open(summary, _lines())
		await _use_window(window)
		await wait_seconds(1.4)
		_assert_every_label_on_screen(screen, "le retour en %s" % window)
		assert_gt(_lines_of(screen.get_node(^"%NotableLine") as WordLabel), 1, "l'objet rare passe à la ligne en %s" % window)


func test_the_whole_typewriter_keyboard_is_on_screen_beside_the_letter() -> void:
	var letter: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters/lettre.json"))
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Typewriter.DEFAULT_CONTEXT)).get("lines", {})
	var week: Array = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))["words"].slice(0, LetterBuilder.MAX_SENTENCES)
	var context := {"lines": lines, "letter": LetterBuilder.sentences(letter, week), "done": letter["done"]}
	for window: Vector2i in WINDOWS:
		var typewriter: Typewriter = TYPEWRITER.instantiate() as Typewriter
		typewriter.speaker = func(_text: String) -> void: pass
		add_child_autofree(typewriter)
		typewriter.start(ExerciseRequest.new("typewriter", week, 0, context, 7))
		await _use_window(window)
		for accents: bool in [false, true]:
			if typewriter.accents_mode != accents:
				typewriter.toggle_accents()
				await wait_process_frames(2)
			_assert_every_label_on_screen(typewriter, "la machine à écrire en %s" % window)
			_assert_on_screen(typewriter.get_node(^"%Keys") as Control, "le clavier en %s" % window)
		for attempt: int in RetryFlow.DEFAULT_MAX_ATTEMPTS:
			for typed: int in "chapeau".length():
				typewriter.type_letter("x")
			await wait_process_frames(6)
		assert_true((typewriter.get_node(^"%Model") as Control).visible, "au dernier essai, le mot est montré")
		_assert_every_label_on_screen(typewriter, "la machine à écrire au dernier essai en %s" % window)
		_assert_on_screen(typewriter.get_node(^"%Keys") as Control, "le clavier au dernier essai en %s" % window)
