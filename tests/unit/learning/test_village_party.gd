extends GutTest
## #327 : la fête du village n'a lieu qu'au retour de la troisième tournée de la semaine ; chaque habitant y dit
## une phrase courte avec un mot de la semaine, et la fête donne l'objet notable.

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const MAX_LINE_WORDS: int = 10

var director: Node
var state: Node
var week_words: Array = []
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/party_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	assert_true(bank.load_file(WEEK_PATH))
	week_words = bank.words
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)


func _round(seed: int, big_success: bool = false) -> Dictionary:
	director.start_round(seed, "2026-12-21")
	while director.current_step()["kind"] != "return":
		director.complete_step([])
	director.big_delivery_success = big_success
	return director.finish_round()


func test_the_party_is_due_after_the_third_round_of_the_week_only() -> void:
	assert_false(VillageParty.is_due(1))
	assert_false(VillageParty.is_due(2))
	assert_true(VillageParty.is_due(3))
	assert_false(VillageParty.is_due(4), "une quatrième tournée ne refait pas la fête")


func test_the_return_of_the_third_round_brings_the_party_and_no_other_does() -> void:
	assert_true(_round(1)["party"].is_empty())
	assert_true(_round(2)["party"].is_empty())
	var third: Dictionary = _round(3, true)
	assert_false(third["party"].is_empty())
	assert_true(_round(4)["party"].is_empty())


func test_the_next_week_starts_without_a_party() -> void:
	_round(1)
	_round(2)
	assert_false(_round(3)["party"].is_empty())
	state.start_new_week()
	assert_true(_round(4)["party"].is_empty())
	assert_true(_round(5)["party"].is_empty())


func test_every_inhabitant_says_one_short_line_with_one_word_of_the_week() -> void:
	var characters: Dictionary = ContextPicker.load_characters()
	var toasts: Array[Dictionary] = VillageParty.toasts(characters, week_words)
	assert_eq(toasts.size(), characters.size(), "chaque habitant parle")
	var written: Array = week_words.map(func(word: Dictionary) -> String: return str(word["text"]))
	for toast: Dictionary in toasts:
		var said: Array = written.filter(func(word: String) -> bool: return str(toast["text"]).contains(word))
		assert_gt(said.size(), 0, "%s dit un mot de la semaine" % toast["id"])
		assert_false(str(toast["text"]).contains(VillageParty.WORD_PLACEHOLDER))
		var spoken_words: Array = Array(str(toast["text"]).split(" ", false)).filter(func(token: String) -> bool: return token.to_lower() != token.to_upper())
		assert_lte(spoken_words.size(), MAX_LINE_WORDS)


func test_two_inhabitants_do_not_say_the_same_word() -> void:
	var toasts: Array[Dictionary] = VillageParty.toasts(ContextPicker.load_characters(), week_words)
	var seen: Dictionary = {}
	for toast: Dictionary in toasts:
		seen[toast["text"]] = true
	assert_eq(seen.size(), toasts.size())


func test_the_party_has_no_line_without_words() -> void:
	assert_true(VillageParty.toasts(ContextPicker.load_characters(), []).is_empty())


func test_the_return_screen_leaves_the_notable_object_to_the_party() -> void:
	var screen: RoundReturn = autofree(load("res://scenes/ui/round_return.tscn").instantiate())
	add_child(screen)
	var notable: Dictionary = {"id": "casquette_doree", "text": "une casquette dorée de facteur"}
	screen.open({"stamps": 3, "notable": notable, "party": [{"id": "x", "name": "X", "text": "Bravo"}]}, {"notable": "Objet : {notable}"})
	assert_eq(screen.notable_line_text(), "", "l'objet est donné à la fête, pas avant")
	screen.open({"stamps": 3, "notable": notable, "party": []}, {"notable": "Objet : {notable}"})
	assert_string_contains(screen.notable_line_text(), "casquette")
