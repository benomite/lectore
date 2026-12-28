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


const SUBJECTS: Array[String] = ["pont", "riviere_soir", "moulin", "ferme", "bibliotheque", "boulangerie_matin", "jardin_gaston", "atelier_zoe", "place_marche", "poste_pluie", "fete_village", "bateau_leon"]
const PLACES: Array[String] = ["post_office", "house_a", "house_b", "house_c", "house_d", "house_e", "house_f"]
const PLACE_AT: Dictionary = {"post_office": Vector2(0.0, -10.0), "house_a": Vector2(-17.0, -5.0), "house_b": Vector2(15.0, -5.0), "house_c": Vector2(-13.0, 11.0), "house_d": Vector2(31.0, 6.0), "house_e": Vector2(13.0, 11.0), "house_f": Vector2(-27.0, 5.5)}
const MAX_DISTANCE_TO_PLACE: float = 25.0


func test_there_are_twelve_postcards_spread_over_every_place() -> void:
	var cards: Array = state.postcards()
	assert_eq(cards.size(), 12)
	var places: Array = cards.map(func(card: Dictionary) -> String: return str(card["place"]))
	for place: String in PLACES:
		assert_true(places.has(place), "aucune carte à %s" % place)


func test_each_postcard_has_its_own_painted_picture_of_a_subject() -> void:
	var pictures: Array = state.postcards().map(func(card: Dictionary) -> String: return str(card["picture"]))
	for subject: String in SUBJECTS:
		var path: String = "res://assets/art/postcards/postcard_%s_v1.png" % subject
		assert_eq(pictures.count(path), 1, "%s : une carte et une seule" % subject)
		assert_true(ResourceLoader.exists(path), "%s : la peinture n'est pas dans le dépôt" % path)
	assert_eq(pictures.size(), SUBJECTS.size())


func test_each_postcard_is_hidden_near_its_place() -> void:
	for card: Dictionary in state.postcards():
		var at: Array = card["position"]
		assert_lt(Vector2(float(at[0]), float(at[1])).distance_to(PLACE_AT[card["place"]]), MAX_DISTANCE_TO_PLACE, "%s est loin de %s" % [card["id"], card["place"]])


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
