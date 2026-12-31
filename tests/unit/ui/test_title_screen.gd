extends GutTest
## P1-14 : l'écran-titre. L'enfant lance et quitte seul, à la manette : un appui du bouton d'action
## lance la tournée, « Quitter » ferme le jeu, l'entrée parent est discrète, tout se lit à voix haute.

const MAIN: PackedScene = preload("res://scenes/main/main.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")

var main: Main
var spoken: Array[String] = []
var quits: int = 0


func before_each() -> void:
	spoken.clear()
	quits = 0
	main = MAIN.instantiate() as Main
	main.autostart_round = false
	main.get_node("Title").takes_its_time = false
	main.quitter = func() -> void: quits += 1
	add_child_autofree(main)
	await wait_process_frames(6)


func after_each() -> void:
	get_tree().paused = false


static func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event


func test_launch_shows_two_places_with_the_mill_one_press_away() -> void:
	var title: TitleScreen = main.title()
	assert_true(title.visible)
	assert_null(main.round_scene, "pas de tournée avant l'appui")
	assert_eq(title.mill_button().text, "Le moulin")
	assert_eq(title.village_button().text, "Le village")
	assert_true(title.mill_button().has_focus(), "le moulin a le focus : un appui suffit")
	assert_eq(title.mill_button().find_valid_focus_neighbor(SIDE_BOTTOM), title.village_button())
	assert_eq(title.mill_button().font_size(), title.village_button().font_size(), "deux lieux de même rang")
	assert_gt(title.village_button().size.y, title.quit_button().size.y)


func test_one_press_of_the_action_button_starts_the_round() -> void:
	main.title().village_button().gui_input.emit(_action(&"interact"))
	assert_not_null(main.round_scene)
	assert_false(main.title().visible)


func test_a_press_on_the_gamepad_a_button_starts_the_round() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	assert_true(InputMap.event_is_action(event, &"interact"))
	main.title().village_button().gui_input.emit(event)
	assert_not_null(main.round_scene)


func test_every_button_is_read_aloud_by_the_read_button() -> void:
	var reader: Node = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)
	main.title().village_button().grab_focus()
	assert_eq(reader.read_aloud(), "Le village. La tournée et les mots de la semaine")
	main.title().quit_button().grab_focus()
	assert_eq(reader.read_aloud(), "Quitter")
	main.title().parent_button().grab_focus()
	assert_eq(reader.read_aloud(), "Espace parent")
	assert_eq(spoken, ["Le village. La tournée et les mots de la semaine", "Quitter", "Espace parent"])


func test_the_first_choice_can_be_heard_but_no_voice_speaks_unasked() -> void:
	main.title().open()
	assert_false(Speech.is_speaking())
	assert_eq(ReadAloud.read_aloud(), "Le moulin. Une histoire à découvrir")


func test_the_mill_opens_pauses_and_gives_the_title_back() -> void:
	main.title().mill_button().gui_input.emit(_action(&"interact"))
	assert_not_null(main.mill_scene)
	assert_false(main.title().visible)
	main.mill_scene.save_dir = ""
	main.start_round()
	assert_null(main.round_scene, "un seul jeu à la fois")
	main.mill_scene.pause_requested.emit()
	assert_not_null(main.pause_card)
	main.back_to_title()
	assert_null(main.mill_scene)
	assert_true(main.title().visible)


func test_quit_works_with_the_gamepad() -> void:
	var title: TitleScreen = main.title()
	var reached: Control = title.village_button()
	for expected: WordLabel in [title.quit_button()]:
		reached = reached.find_valid_focus_neighbor(SIDE_BOTTOM)
		assert_eq(reached, expected)
	reached.grab_focus()
	title.quit_button().gui_input.emit(_action(&"interact"))
	assert_eq(quits, 1)
	assert_null(main.round_scene)


func test_parent_entry_is_visible_but_discreet() -> void:
	var title: TitleScreen = main.title()
	var parent_button: WordLabel = title.parent_button()
	assert_true(parent_button.is_visible_in_tree())
	assert_ne(parent_button.text, "")
	assert_lt(parent_button.size.y, title.quit_button().size.y)
	assert_eq(parent_button.modulate, Color.WHITE, "pas grisé : il a l'air disponible")
	assert_lt(parent_button.font_size(), title.quit_button().font_size())
	var asked: Array[bool] = [false]
	main.parent_requested.connect(func() -> void: asked[0] = true)
	parent_button.gui_input.emit(_action(&"interact"))
	assert_true(asked[0])
	assert_null(main.round_scene, "l'espace parent ne lance pas de tournée")


func test_the_words_are_ink_on_bare_paper_and_never_on_the_painting() -> void:
	var title: TitleScreen = main.title()
	assert_eq(title.name_label().text, "Lectore")
	var paper: ShaderMaterial = title.get_node("BarePaper").material
	assert_eq(paper.get_shader_parameter(&"paper_color"), Palette.LABEL_BG)
	var painting_starts_at: float = title.size.x * BarePaper.MIDDLE.x - title.size.y * BarePaper.HALF_SIZE.x
	for words: WordLabel in [title.name_label(), title.mill_button(), title.village_button(), title.quit_button(), title.parent_button()] + title.promises():
		assert_true(words.get_theme_stylebox(&"panel") is StyleBoxEmpty, "pas de cadre autour de « %s »" % words.text)
		assert_lt(words.get_global_rect().end.x, painting_starts_at, words.text)


func test_each_choice_repaints_the_place_it_leads_to() -> void:
	var title: TitleScreen = main.title()
	assert_true(title.painting().place is MillScene)
	title.village_button().grab_focus()
	assert_true(title.painting().place is RoundScene)
	title.mill_button().grab_focus()
	assert_true(title.painting().place is MillScene)


func test_the_painted_places_never_share_one_world() -> void:
	var title: TitleScreen = main.title()
	title.village_button().grab_focus()
	var worlds: Array[World3D] = []
	for view: Node in main.find_children("World", "SubViewport", true, false):
		worlds.append((view as SubViewport).find_world_3d())
	assert_eq(worlds.size(), 2)
	assert_ne(worlds[0], worlds[1])


func test_the_postman_of_a_painting_does_not_walk() -> void:
	main.title().village_button().grab_focus()
	for postman: Node in main.find_children("Postman", "", true, false):
		assert_false((postman as Postman).controlled)


func test_the_painting_is_the_very_place_one_plays_in_so_nothing_loads_on_the_way() -> void:
	var painted: Control = main.title().painting().place
	main.title().takes_its_time = true
	main.title().mill_button().gui_input.emit(_action(&"interact"))
	assert_eq(main.mill_scene, painted)
	assert_true(main.mill_scene.is_free() and main.mill_scene.postman().controlled, "on marche dès l'appui")
	main.title().mill_button().gui_input.emit(_action(&"interact"))
	assert_eq(main.find_children("*", "MillScene", false, false).size(), 1, "deux appuis n'ouvrent qu'un moulin")
	await wait_seconds(TitleScreen.SETS_OUT_IN + 0.4)
	assert_false(main.title().visible)
	assert_eq(main.mill_scene.view().get_camera_3d().h_offset, 0.0)


func test_a_choice_made_before_its_painting_is_dry_still_opens_the_right_place() -> void:
	main.title().takes_its_time = true
	main.title().village_button().grab_focus()
	main.title().village_button().gui_input.emit(_action(&"interact"))
	await wait_seconds(BarePaper.WASHES_AWAY_IN + TitleScreen.SETS_OUT_IN + 0.4)
	assert_true(main.round_scene.visible and main.round_scene.can_process())
	assert_false(main.title().visible)


func test_the_place_that_is_not_shown_sleeps_and_draws_nothing() -> void:
	var village: RoundScene = main.find_children("*", "RoundScene", false, false)[0]
	assert_false(village.visible or village.can_process())
	assert_eq(village.view().render_target_update_mode, SubViewport.UPDATE_DISABLED)
	main.go_to_the_mill()
	assert_true(main.mill_scene.can_process())
	assert_false(village.can_process())


func test_behind_the_parent_space_both_places_sleep() -> void:
	main.open_parent_space()
	for place: Node in main.find_children("*", "MillScene", false, false) + main.find_children("*", "RoundScene", false, false):
		assert_false((place as Control).visible)
	main.close_parent_space()
	assert_true(main.title().painting().is_out())


func test_coming_back_from_the_village_shows_the_village_again() -> void:
	main.start_round()
	main.back_to_title()
	assert_true(main.title().village_button().has_focus())
	assert_true(main.title().painting().place is RoundScene)
	assert_null(main.round_scene)


func test_a_round_has_a_single_village_with_its_pond_sign() -> void:
	main.start_round()
	await wait_process_frames(2)
	var pond_sign: String = (main.round_scene.get_node("Village/WorldView/World/PostOfficeSquare/Pond") as VillagePlace).sign_text()
	var written: Array[Node] = get_tree().get_nodes_in_group(WorldText.SHEETS)
	assert_eq(written.filter(func(words: Node) -> bool: return (words as WorldText).text == pond_sign).size(), 1)


func test_the_words_stand_in_one_column_inside_the_screen_and_are_easy_to_touch() -> void:
	var title: TitleScreen = main.title()
	var screen: Rect2 = Rect2(Vector2.ZERO, title.size)
	var column: float = title.mill_button().get_global_rect().position.x
	for button: WordLabel in [title.mill_button(), title.village_button(), title.quit_button(), title.parent_button()] + title.promises():
		assert_true(screen.encloses(button.get_global_rect()), button.text)
		assert_eq(button.get_global_rect().position.x, column, "dans une même colonne")
	for place: WordLabel in [title.mill_button(), title.village_button()]:
		assert_gte(place.size.y, 56.0, "assez haut pour un doigt d'enfant")


func test_every_text_of_the_title_is_read_aloud() -> void:
	var reader: Node = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)
	var title: TitleScreen = main.title()
	for label: WordLabel in [title.name_label(), title.quit_button()]:
		label.grab_focus()
		assert_eq(reader.read_aloud(), label.text)
	assert_eq(spoken, ["Lectore", "Quitter"])


func _profile(places: Array[String]) -> Node:
	var state: Node = autofree(GAME_STATE.new())
	state.places = places
	return state


func _open_the_map_from_the_pause() -> VillageMap:
	main.start_round()
	main.open_pause()
	assert_eq(main.pause_card.map_button().text, "La carte du village")
	main.pause_card.map_button().gui_input.emit(_action(&"interact"))
	return main.keepsakes.village_map


func test_a_fresh_save_shows_only_the_post_office_and_no_postman_arrow() -> void:
	main.game_state = _profile([] as Array[String])
	var map: VillageMap = _open_the_map_from_the_pause()
	assert_true(map.is_open())
	assert_eq(map.label_texts(), ["La Poste"] as Array[String])
	assert_false(map.get_node("Root/Marks/PostmanMark").visible)


func test_delivered_places_show_their_names_and_every_label_is_read_aloud() -> void:
	main.game_state = _profile(["HouseA", "HouseC"] as Array[String])
	var map: VillageMap = _open_the_map_from_the_pause()
	map.speaker = func(text: String) -> void: spoken.append(text)
	assert_eq(map.label_texts(), ["La Poste", "Le Pain", "Le Jardin"] as Array[String])
	for place: String in ["PostOffice", "HouseA", "HouseC"]:
		assert_true(map.aim(place))
		assert_eq(map.read_aloud(), map.label_for(place).text)
	assert_eq(spoken, ["La Poste", "Le Pain", "Le Jardin"])


func test_interact_closes_the_map_and_brings_back_the_pause() -> void:
	main.game_state = _profile([] as Array[String])
	_open_the_map_from_the_pause()._unhandled_input(_action(&"interact"))
	assert_null(main.keepsakes)
	assert_true(main.pause_card.visible)
	assert_true(get_tree().paused)


func test_no_button_leaves_a_round_in_progress() -> void:
	main.start_round()
	main.get_viewport().push_input(_action(&"ui_cancel"))
	await wait_frames(2)
	assert_not_null(main.round_scene, "un appui par mégarde ne jette pas la tournée")
	assert_false(main.title().visible)


func test_quitting_mid_round_resumes_the_week_where_it_was() -> void:
	var dir: String = ProjectSettings.globalize_path("res://.godot/test_saves/title_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	assert_true(bank.load_file("res://tests/fixtures/week_ce2.json"))
	var progress: Node = autofree(PROGRESS.new())
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = dir
	state.progress = progress
	var first: Node = _director(bank, progress, state)
	first.start_round(1, "2026-12-21")
	var role_first: String = first.plan.role
	# Jeu fermé en route : rien n'entre dans l'historique, la relance rejoue le même rôle.
	assert_eq(state.history().size(), 0)
	var relaunch: Node = _director(bank, progress, state)
	relaunch.start_round(2, "2026-12-22")
	assert_eq(relaunch.plan.role, role_first)
	# Une tournée menée jusqu'au retour compte : la suivante prend le rôle suivant.
	relaunch.finish_round()
	var next: Node = _director(bank, progress, state)
	next.start_round(3, "2026-12-23")
	assert_ne(next.plan.role, role_first)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _director(bank: Node, progress: Node, state: Node) -> Node:
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	return director
