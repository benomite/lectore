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
	main.quitter = func() -> void: quits += 1
	add_child_autofree(main)
	await wait_process_frames(2)


static func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event


func test_launch_shows_the_title_with_the_big_start_button_focused() -> void:
	var title: TitleScreen = main.title()
	assert_true(title.visible)
	assert_null(main.round_scene, "pas de tournée avant l'appui")
	assert_eq(title.start_button().text, "Partir en tournée")
	assert_true(title.start_button().has_focus(), "le bouton de départ a le focus : un appui suffit")
	assert_gt(title.start_button().size.y, title.quit_button().size.y)


func test_one_press_of_the_action_button_starts_the_round() -> void:
	main.title().start_button().gui_input.emit(_action(&"interact"))
	assert_not_null(main.round_scene)
	assert_false(main.title().visible)


func test_a_press_on_the_gamepad_a_button_starts_the_round() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	assert_true(InputMap.event_is_action(event, &"interact"))
	main.title().start_button().gui_input.emit(event)
	assert_not_null(main.round_scene)


func test_every_button_is_read_aloud_by_the_read_button() -> void:
	var reader: Node = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)
	main.title().start_button().grab_focus()
	assert_eq(reader.read_aloud(), "Partir en tournée")
	main.title().quit_button().grab_focus()
	assert_eq(reader.read_aloud(), "Quitter")
	main.title().parent_button().grab_focus()
	assert_eq(reader.read_aloud(), "Espace parent")
	assert_eq(spoken, ["Partir en tournée", "Quitter", "Espace parent"])


func test_title_says_its_start_button_when_it_opens() -> void:
	var title: TitleScreen = main.title()
	title.greet = true
	title.speaker = func(text: String) -> void: spoken.append(text)
	title.open()
	assert_eq(spoken, ["Partir en tournée"])


func test_quit_works_with_the_gamepad() -> void:
	var title: TitleScreen = main.title()
	# Bas de la croix : le focus passe de « Partir » à « Quitter », le bouton d'action ferme.
	var next: Control = title.start_button().find_valid_focus_neighbor(SIDE_BOTTOM)
	assert_eq(next, title.quit_button())
	next.grab_focus()
	title.quit_button().gui_input.emit(_action(&"interact"))
	assert_eq(quits, 1)
	assert_null(main.round_scene)


func test_parent_entry_is_visible_but_discreet() -> void:
	var title: TitleScreen = main.title()
	var parent_button: WordLabel = title.parent_button()
	assert_true(parent_button.is_visible_in_tree())
	assert_ne(parent_button.text, "")
	assert_lt(parent_button.size.y, title.start_button().size.y / 2.0)
	assert_lt(parent_button.modulate.a, 1.0)
	var asked: Array[bool] = [false]
	main.parent_requested.connect(func() -> void: asked[0] = true)
	parent_button.gui_input.emit(_action(&"interact"))
	assert_true(asked[0])
	assert_null(main.round_scene, "l'espace parent ne lance pas de tournée")


func _profile(places: Array[String]) -> Node:
	var state: Node = autofree(GAME_STATE.new())
	state.places = places
	return state


func test_the_map_button_asks_for_the_map_and_is_read_aloud() -> void:
	var title: TitleScreen = main.title()
	var asked: Array[bool] = [false]
	title.map_requested.connect(func() -> void: asked[0] = true)
	title.map_button().gui_input.emit(_action(&"interact"))
	assert_true(asked[0])
	assert_eq(title.map_button().text, "La carte du village")
	main.village_map.close()
	var reader: Node = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)
	title.map_button().grab_focus()
	assert_eq(reader.read_aloud(), "La carte du village")


func test_a_fresh_save_shows_only_the_post_office_and_no_postman_arrow() -> void:
	main.game_state = _profile([] as Array[String])
	main.title().map_button().gui_input.emit(_action(&"interact"))
	var map: VillageMap = main.village_map
	assert_true(map.is_open())
	assert_false(main.title().visible)
	assert_eq(map.label_texts(), ["Bureau de poste"] as Array[String])
	assert_false(map.get_node("Root/Marks/PostmanMark").visible)


func test_delivered_places_show_their_names_and_every_label_is_read_aloud() -> void:
	main.game_state = _profile(["HouseA", "HouseC"] as Array[String])
	main.open_map()
	var map: VillageMap = main.village_map
	map.speaker = func(text: String) -> void: spoken.append(text)
	assert_eq(map.label_texts(), ["Bureau de poste", "Boulangerie", "Jardin de Papi Gaston"] as Array[String])
	for place: String in ["PostOffice", "HouseA", "HouseC"]:
		assert_true(map.aim(place))
		assert_eq(map.read_aloud(), map.label_for(place).text)
	assert_eq(spoken, ["Bureau de poste", "Boulangerie", "Jardin de Papi Gaston"])


func test_interact_or_cancel_brings_back_the_title() -> void:
	main.game_state = _profile([] as Array[String])
	for name: StringName in [&"interact", &"cancel"]:
		main.open_map()
		assert_false(main.title().visible)
		main.village_map._unhandled_input(_action(name))
		assert_false(main.village_map.is_open())
		assert_true(main.title().visible, "%s ramène au titre" % name)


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
