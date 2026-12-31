extends GutTest
## #100 : l'écran parent « Suivi » (direction B, docs/captures/56/direction.md), ouvert avec une
## sauvegarde de test : mots par groupe, détails par mot, temps joué par semaine, état vide, clavier.

const SCENE: PackedScene = preload("res://scenes/parent/suivi_screen.tscn")
const MAIN: PackedScene = preload("res://scenes/main/main.tscn")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const MIN_READABLE_FONT_SIZE: int = 28

var screen: SuiviScreen
var bank: Node
var progress: Node
var state: Node
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/suivi_%d" % Time.get_ticks_usec())
	bank = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	progress = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _h(date: String, success: bool, attempts: int = 1, wrong: Array = []) -> Dictionary:
	return {"date": date, "template": "fix_label", "success": success, "attempts": attempts, "wrong": wrong}


func _round(week: String, date: String, words: Array, duration_s: float) -> void:
	SaveStore.append_round(save_dir, {"date": date, "week": week, "words": words, "results": [], "duration_s": duration_s, "free_time_s": 0.0})


## Une semaine en cours (2026-W52) : chapeau acquis, gateau et oiseau résistent, bateau en cours,
## les autres mots jamais joués (en cours). Une semaine passée (2026-W51) avec chapeau et gateau.
func _fixture_save() -> void:
	progress.words = {
		"chapeau": {"stage": "mastered", "help_level": 0, "history": [_h("2026-12-18", true), _h("2026-12-21", true)]},
		"gateau": {"stage": "rebuild", "help_level": 2, "history": [
			_h("2026-12-18", false, 3, ["gato", "gato"]), _h("2026-12-19", true), _h("2026-12-21", false, 3, ["gato", "gateau"])]},
		"oiseau": {"stage": "recognize", "help_level": 0, "history": [_h("2026-12-19", false, 2, ["oisau"]), _h("2026-12-21", false, 2, ["oisau"])]},
		"bateau": {"stage": "rebuild", "help_level": 0, "history": [_h("2026-12-21", true)]},
	}
	_round("2026-W51", "2026-12-15", ["chapeau", "gateau"], 600.0)
	_round("2026-W52", "2026-12-21", ["chapeau", "gateau", "oiseau", "bateau"], 1200.0)
	_round("2026-W52", "2026-12-22", ["gateau", "oiseau"], 900.0)


func _open() -> void:
	screen = SCENE.instantiate() as SuiviScreen
	screen.word_bank = bank
	screen.progress = progress
	screen.game_state = state
	add_child_autofree(screen)
	screen.open()
	await wait_process_frames(2)


func _labels(node: Node, out: Array[String]) -> Array[String]:
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_labels(child, out)
	return out


func _key(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func test_the_current_week_words_fall_in_the_three_groups() -> void:
	_fixture_save()
	await _open()
	assert_eq(screen.displayed_words("resisting"), ["gateau", "oiseau"] as Array[String])
	assert_eq(screen.displayed_words("acquired"), ["chapeau"] as Array[String])
	var in_progress: Array[String] = screen.displayed_words("in_progress")
	assert_true(in_progress.has("bateau"))
	assert_true(in_progress.has("lapin"), "un mot jamais joué est en cours")
	assert_eq(in_progress.size(), 7)


func test_rows_are_sorted_resisting_first_then_in_progress_then_acquired() -> void:
	_fixture_save()
	await _open()
	var order: Array[String] = []
	for row: Dictionary in screen._rows:
		order.append(row["status"])
	var expected: Array[String] = []
	for status: String in SuiviScreen.STATUS_ORDER:
		for s: String in order:
			if s == status:
				expected.append(s)
	assert_eq(order, expected)
	assert_eq(screen._rows[0]["status"], "resisting")
	assert_eq(screen._rows[screen._rows.size() - 1]["id"], "chapeau")


func test_each_word_shows_its_step_its_last_times_and_its_typical_errors() -> void:
	_fixture_save()
	await _open()
	var texts: Array[String] = _labels(screen, [])
	assert_true(texts.has("gâteau"))
	assert_true(texts.has("gato ×3"), "« gato » choisi 3 fois")
	assert_true(texts.has("gateau ×1"))
	assert_true(texts.has("oisau ×2"))
	assert_true(texts.has("recompose"))
	assert_true(texts.has("acquis"))
	assert_true(texts.has("✗ ✓ ✗"), "gâteau : raté, réussi du premier coup, raté")
	assert_true(texts.has("●●●○○"), "recompose : 3 points sur 5")
	assert_true(texts.has("●●●●●"), "acquis : 5 points")


func test_recent_marks_oldest_first_and_only_first_try_counts_as_success() -> void:
	var record: Dictionary = {"history": [_h("d1", true), _h("d2", true, 2), _h("d3", false), _h("d4", true), _h("d5", true)]}
	assert_eq(SuiviScreen.recent_marks(record), ["✗", "✗", "✓", "✓"] as Array[String])
	assert_eq(SuiviScreen.recent_marks({}), [] as Array[String])


func test_time_played_and_rounds_per_week_for_the_current_and_past_weeks() -> void:
	_fixture_save()
	await _open()
	assert_eq(screen.weeks.size(), 2)
	var column: Array[String] = _labels(screen._week_column, [])
	assert_true(column.has("Semaine 52 · en cours"))
	assert_true(column.has("2 tournées · 35 min"))
	assert_true(column.has("Semaine 51"))
	assert_true(column.has("1 tournée · 10 min"))
	var cards: Array[String] = _labels(screen._detail, [])
	assert_true(cards.has("35 min"))
	assert_true(cards.has("2"), "2 tournées cette semaine")


func test_clicking_a_past_week_lists_the_words_played_that_week() -> void:
	_fixture_save()
	await _open()
	screen.week_buttons()[1].pressed.emit()
	assert_eq(screen.selected, 1)
	assert_eq(screen.displayed_words("resisting"), ["gateau"] as Array[String])
	assert_eq(screen.displayed_words("acquired"), ["chapeau"] as Array[String])
	assert_true(_labels(screen._detail, []).has("10 min"))


## Une tournée de la semaine `week` qui a joué « être et avoir » à la lettre mouillée et à la phrase à trou.
func _rule_round(week: String, date: String) -> void:
	var results: Array = [
		{"item_id": "chapeau", "success": true, "attempts": 1},
		{"item_id": "je_suis", "success": true, "attempts": 1},
		{"item_id": "nous_avons", "success": true, "attempts": 2},
		{"item_id": "vous_etes", "success": false, "attempts": 3},
		{"item_id": "prenom_a_un_velo_rouge", "success": true, "attempts": 1},
	]
	var deliveries: Array = [
		{"template": "wet_letter", "items": ["etre_avoir_present"]},
		{"template": "missing_word", "items": ["etre_avoir_present"]},
		{"template": "fix_label", "items": ["chapeau"]},
	]
	var words: Array = results.map(func(r: Dictionary) -> String: return r["item_id"])
	SaveStore.append_round(save_dir, {"date": date, "week": week, "words": words, "plan": {"deliveries": deliveries}, "results": results, "duration_s": 700.0, "free_time_s": 0.0})


func test_the_week_shows_how_the_child_did_on_the_rule() -> void:
	_fixture_save()
	_rule_round("2026-W52", "2026-12-23")
	await _open()
	assert_true(screen._detail.has_node("Rule"), "le cadre de la règle")
	var texts: Array[String] = _labels(screen._detail.get_node("Rule"), [])
	assert_true(texts.has("Règle : Être et avoir au présent"))
	assert_true(texts.has("Trouvées du premier coup : 2"))
	assert_true(texts.has("je suis"))
	assert_true(texts.has("Le facteur a un vélo rouge."))
	assert_true(texts.has("Trouvées après un indice : 1"))
	assert_true(texts.has("nous avons"))
	assert_false(texts.has("vous êtes"), "la réponse montrée n'est pas une forme trouvée")
	assert_false(texts.has("chapeau"), "les mots ont leur tableau")


func test_a_week_without_rule_has_no_rule_panel_and_rule_items_are_not_words() -> void:
	_fixture_save()
	await _open()
	assert_false(screen._detail.has_node("Rule"))
	_rule_round("2026-W50", "2026-12-08")
	await _open()
	screen.select_week(screen.weeks.size() - 1)
	assert_true(screen._detail.has_node("Rule"), "une semaine passée garde sa règle")
	assert_eq(screen._rows.map(func(row: Dictionary) -> String: return row["id"]), ["chapeau"], "les items de la règle ne sont pas des mots")


func test_up_and_down_arrows_change_the_week_and_escape_goes_back() -> void:
	_fixture_save()
	await _open()
	var backs: Array[int] = [0]
	screen.back_requested.connect(func() -> void: backs[0] += 1)
	screen._input(_key(&"ui_down"))
	assert_eq(screen.selected, 1)
	screen._input(_key(&"ui_down"))
	assert_eq(screen.selected, 1, "pas plus loin que la plus ancienne")
	screen._input(_key(&"ui_up"))
	assert_eq(screen.selected, 0)
	screen._input(_key(&"ui_cancel"))
	assert_eq(backs[0], 1)
	screen.back_button().pressed.emit()
	assert_eq(backs[0], 2)


func test_an_empty_save_shows_a_readable_empty_state_not_an_error() -> void:
	await _open()
	assert_true(screen.shows_empty_state())
	assert_true(_labels(screen, []).has("Pas encore de tournée cette semaine"))
	assert_eq(screen.weeks.size(), 1, "la semaine en cours figure toujours")
	assert_true(_labels(screen._week_column, []).has("0 tournée · 0 min"))
	assert_eq(screen.displayed_words("resisting").size(), 0)


func test_with_no_week_recorded_at_all_a_plain_sentence_replaces_the_boxes() -> void:
	bank.week = ""
	await _open()
	assert_true(screen.weeks.is_empty())
	assert_true(screen.shows_empty_state())
	assert_true(_labels(screen._detail, []).has(SuiviScreen.NO_WEEK_TEXT))
	assert_eq(screen._detail.get_child_count(), 1, "la phrase seule, sans cartes de chiffres vides")


func test_a_week_without_round_shows_only_the_sentence() -> void:
	await _open()
	assert_eq(_labels(screen._detail, []), [SuiviScreen.EMPTY_TEXT] as Array[String])


func test_the_screens_use_the_game_palette_and_readable_text() -> void:
	_fixture_save()
	await _open()
	assert_eq(screen.theme.default_font_size, ParentTheme.BODY_FONT_SIZE)
	assert_gte(ParentTheme.BODY_FONT_SIZE, MIN_READABLE_FONT_SIZE)
	assert_eq((screen.theme.get_stylebox("normal", "Button") as StyleBoxFlat).bg_color, Palette.LABEL_BG)
	assert_eq(screen.theme.get_color("font_color", "Label"), Palette.TEXT)
	assert_null(_small_label(screen), "aucun texte plus petit que le texte du jeu")


func _small_label(node: Node) -> Label:
	if node is Label and not (node as Label).text.is_empty() and (node as Label).get_theme_font_size("font_size") < ParentTheme.BODY_FONT_SIZE:
		return node as Label
	for child: Node in node.get_children():
		var found: Label = _small_label(child)
		if found != null:
			return found
	return null


func test_the_parent_entry_of_the_title_reaches_suivi_only_behind_the_lock() -> void:
	var main: Main = MAIN.instantiate() as Main
	main.autostart_round = false
	add_child_autofree(main)
	await wait_process_frames(6)
	var asked: Array[bool] = [false]
	main.parent_requested.connect(func() -> void: asked[0] = true)
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	main.title().parent_button().gui_input.emit(event)
	await wait_process_frames(2)
	assert_true(asked[0])
	assert_not_null(main.parent_space, "l'espace parent s'ouvre, pas Suivi")
	assert_null(main.suivi_screen, "Suivi reste derrière le verrou")
	assert_false(main.title().visible)
	assert_null(main.round_scene)
	main.parent_space.lock_number = 47
	assert_true(main.parent_space.answer_lock("47"))
	main.parent_space.suivi_requested.emit()
	assert_true(main.suivi_screen.visible)
	assert_false(main.parent_space.visible)
	main.suivi_screen.back_button().pressed.emit()
	assert_false(main.suivi_screen.visible)
	assert_true(main.parent_space.visible)
