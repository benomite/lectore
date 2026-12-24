extends GutTest
## #123 : cartes postales du jeu libre : données, sauvegarde, prochaine carte à chercher.

const GAME_STATE := preload("res://scripts/core/game_state.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")

var state: Node
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/postcards_%d" % Time.get_ticks_usec())
	state = _new_state()


func _new_state() -> Node:
	var s: Node = autofree(GAME_STATE.new())
	s.save_dir = save_dir
	s.progress = autofree(PROGRESS.new())
	return s


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _reload() -> Node:
	var other: Node = _new_state()
	other.load_all()
	return other


func test_data_has_complete_postcards() -> void:
	var cards: Array = state.postcards()
	assert_gt(cards.size(), 1)
	for card: Dictionary in cards:
		for key: String in ["id", "riddle", "place", "position", "text"]:
			assert_true(card.has(key), "%s manque" % key)


func test_find_is_saved_and_loaded() -> void:
	var first: String = state.next_postcard()["id"]
	state.record_postcard_found(first)
	assert_eq(_reload().postcards_found, [first] as Array[String])


func test_old_profile_without_postcards_loads_empty() -> void:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var f := FileAccess.open(save_dir.path_join(SaveStore.PROFILE_FILE), FileAccess.WRITE)
	f.store_string('{"version": 1, "rewards": ["timbre_moulin"]}')
	f.close()
	var loaded: Node = _reload()
	assert_eq(loaded.postcards_found.size(), 0)
	assert_eq(loaded.rewards, ["timbre_moulin"] as Array[String])


func test_same_find_twice_is_recorded_once() -> void:
	state.record_postcard_found("carte_poste")
	state.record_postcard_found("carte_poste")
	assert_eq(state.postcards_found, ["carte_poste"] as Array[String])
	assert_eq(_reload().postcards_found, ["carte_poste"] as Array[String])


func test_next_postcard_is_first_not_found_then_none() -> void:
	var cards: Array = state.postcards()
	assert_eq(state.next_postcard()["id"], cards[0]["id"])
	state.record_postcard_found(cards[0]["id"])
	assert_eq(state.next_postcard()["id"], cards[1]["id"])
	for card: Dictionary in cards:
		state.record_postcard_found(card["id"])
	assert_eq(state.next_postcard(), {})
