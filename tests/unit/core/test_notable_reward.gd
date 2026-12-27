extends GutTest
## #72 : réussir la grande livraison (`big_delivery_success`) donne un objet notable, distinct de la
## récompense ordinaire : le prochain pas encore possédé, sauvegardé, annoncé au retour, jamais deux fois.

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const RETURN_SCENE := preload("res://scenes/ui/round_return.tscn")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const REWARDS_PATH: String = "res://data/rewards.json"

var director: Node
var progress: Node
var state: Node
var save_dir: String = ""
var notable: Array = []


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/notable_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	assert_true(bank.load_file(WEEK_PATH))
	progress = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	notable = (JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH)) as Dictionary)["notable"]


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _round(seed: int, big_success: bool) -> Dictionary:
	director.start_round(seed, "2026-12-21")
	while director.current_step()["kind"] != "return":
		director.complete_step([])
	director.big_delivery_success = big_success
	return director.finish_round()


func test_notable_data_is_not_empty_and_distinct_from_ordinary_rewards() -> void:
	var ordinary: Array = (JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH)) as Dictionary)["rewards"]
	assert_gt(notable.size(), 1)
	for item: Dictionary in notable:
		for r: Dictionary in ordinary:
			assert_ne(item["id"], r["id"])


func test_choice_is_the_first_not_owned() -> void:
	var list: Array = [{"id": "a", "text": "A"}, {"id": "b", "text": "B"}]
	assert_eq(RoundBuilder.notable_for(list, [])["id"], "a")
	assert_eq(RoundBuilder.notable_for(list, ["a", "x"])["id"], "b")
	assert_true(RoundBuilder.notable_for(list, ["a", "b"]).is_empty(), "tout possédé : rien de plus")
	assert_true(RoundBuilder.notable_for([], []).is_empty())


func test_success_gives_notable_and_ordinary_reward() -> void:
	var summary: Dictionary = _round(5, true)
	assert_true(summary["big_delivery_success"])
	assert_eq(summary["notable"]["id"], notable[0]["id"])
	assert_false(summary["reward"].is_empty(), "la récompense ordinaire reste donnée")
	assert_ne(summary["reward"]["id"], summary["notable"]["id"])
	assert_true(state.rewards.has(notable[0]["id"]))


func test_failure_gives_only_the_ordinary_reward() -> void:
	var summary: Dictionary = _round(5, false)
	assert_false(summary["big_delivery_success"])
	assert_true(summary["notable"].is_empty())
	assert_false(summary["reward"].is_empty())
	for item: Dictionary in notable:
		assert_false(state.rewards.has(item["id"]))


func test_flag_is_reset_for_the_next_round() -> void:
	_round(5, true)
	director.start_round(6, "2026-12-22")
	assert_false(director.big_delivery_success)


func test_notable_is_saved_across_relaunch() -> void:
	_round(5, true)
	var again: Node = autofree(GAME_STATE.new())
	again.save_dir = save_dir
	again.progress = autofree(PROGRESS.new())
	again.load_all()
	assert_true(again.rewards.has(notable[0]["id"]), "l'objet notable survit au relancement")


func test_never_given_twice_then_next_one() -> void:
	var first: Dictionary = _round(5, true)
	director.summary = {}
	var second: Dictionary = _round(6, true)
	assert_eq(first["notable"]["id"], notable[0]["id"])
	assert_eq(second["notable"]["id"], notable[1]["id"], "le suivant, pas le même")
	var count: int = 0
	for id: String in state.rewards:
		if id == notable[0]["id"]:
			count += 1
	assert_eq(count, 1)


func test_all_owned_gives_no_notable() -> void:
	for item: Dictionary in notable:
		state.add_reward(item["id"])
	var summary: Dictionary = _round(5, true)
	assert_true(summary["notable"].is_empty())


func test_return_screen_announces_and_reads_the_notable() -> void:
	var screen: RoundReturn = RETURN_SCENE.instantiate()
	add_child_autofree(screen)
	var spoken: Array[String] = []
	screen.speaker = func(text: String) -> void: spoken.append(text)
	var lines: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json")) as Dictionary)["lines"]
	screen.open({"stamps": 1, "reward": {"id": "timbre_moulin", "text": "un timbre"}, "notable": notable[0]}, lines)
	assert_string_contains(screen.notable_line_text(), str(notable[0]["text"]))
	assert_string_contains(spoken[0], str(notable[0]["text"]))
	screen.open({"stamps": 1, "reward": {"id": "timbre_moulin", "text": "un timbre"}, "notable": {}}, lines)
	assert_eq(screen.notable_line_text(), "", "pas de ligne notable sans objet notable")
