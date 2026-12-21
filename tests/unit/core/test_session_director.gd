extends GutTest
## P1-11 : SessionDirector enchaîne tri → 3 livraisons → retour, transmet les résultats, et le
## retour donne toujours un tampon et une récompense, quel que soit le nombre d'erreurs.

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
var director: Node
var progress: Node
var state: Node
var save_dir: String = ""


func before_each() -> void:
	# Sous .godot/ (ignoré par git) : inscriptible même dans le bac à sable d'un agent.
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/director_%d" % Time.get_ticks_usec())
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


func after_each() -> void:
	_clear_save()
	DirAccess.remove_absolute(save_dir)


func _clear_save() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))


## Les résultats d'un exercice joué tout faux : 3 essais ratés, réponse montrée puis validée.
static func _all_wrong(step: Dictionary) -> Array[ExerciseResult]:
	var out: Array[ExerciseResult] = []
	for id: String in (step["request"] as ExerciseRequest).item_ids():
		var r := ExerciseResult.new()
		r.item_id = id
		r.attempts = RetryFlow.DEFAULT_MAX_ATTEMPTS
		r.help_used.append(RetryFlow.ANSWER_SHOWN)
		out.append(r)
	return out


static func _all_right(step: Dictionary) -> Array[ExerciseResult]:
	var out: Array[ExerciseResult] = []
	for id: String in (step["request"] as ExerciseRequest).item_ids():
		var r := ExerciseResult.new()
		r.item_id = id
		r.attempts = 1
		r.success = true
		out.append(r)
	return out


func _play(seed: int, answers: Callable) -> Dictionary:
	director.start_round(seed, "2026-12-21")
	var kinds: Array[String] = []
	while director.current_step()["kind"] != "return":
		kinds.append(director.current_step()["kind"])
		director.complete_step(answers.call(director.current_step()))
	assert_eq(kinds, ["sort", "delivery", "delivery", "delivery"] as Array[String])
	return director.finish_round()


func test_round_runs_sort_three_deliveries_then_return() -> void:
	watch_signals(director)
	var summary: Dictionary = _play(5, _all_right)
	assert_signal_emit_count(director, "step_started", 5, "tri, 3 livraisons, retour")
	assert_signal_emitted(director, "round_finished")
	assert_false(director.is_running())
	assert_eq(summary["errors"], 0)


func test_all_wrong_round_still_gets_a_stamp_and_a_reward() -> void:
	var summary: Dictionary = _play(5, _all_wrong)
	assert_gt(summary["errors"], 0)
	assert_eq(summary["stamps"], 1, "un tampon sur la carte")
	assert_false(str(summary["reward"].get("text", "")).is_empty(), "une récompense")
	assert_true(state.rewards.has(summary["reward"]["id"]), "la récompense est gardée")


func test_errors_change_nothing_on_the_return() -> void:
	var wrong: Dictionary = _play(5, _all_wrong)
	_clear_save()
	state.rewards.clear()
	var right: Dictionary = _play(5, _all_right)
	assert_eq(wrong["stamps"], right["stamps"])
	assert_eq(wrong["reward"], right["reward"])


func test_each_round_adds_a_stamp_and_history_and_progress() -> void:
	_play(1, _all_wrong)
	var second: Dictionary = _play(2, _all_right)
	assert_eq(second["stamps"], 2)
	assert_eq(state.history().size(), 2)
	assert_eq(state.history()[1]["role"], "practice", "la 2e tournée de la semaine s'entraîne")
	assert_false(progress.words.is_empty(), "les résultats vont dans la progression")
	assert_ne(state.rewards[0], state.rewards[1], "une nouvelle récompense à chaque tournée")


func test_finish_round_twice_gives_one_stamp() -> void:
	var summary: Dictionary = _play(3, _all_right)
	assert_eq(director.finish_round(), summary)
	assert_eq(state.history().size(), 1)


func test_complete_step_without_results_still_moves_on() -> void:
	director.start_round(4, "2026-12-21")
	for i in 4:
		director.complete_step([])
	assert_eq(director.current_step()["kind"], "return", "un exercice sans résultat ne bloque pas la tournée")
