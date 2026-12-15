extends GutTest
## P1-12 : la progression, les récompenses et l'historique survivent à un relancement.

var _dir: String


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("lectore_save_%d" % Time.get_ticks_usec())


func after_each() -> void:
	for f: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)


func _result(id: String, success: bool, attempts: int) -> ExerciseResult:
	var r := ExerciseResult.new()
	r.item_id = id
	r.success = success
	r.attempts = attempts
	return r


func _new_state() -> Node:
	var state: Node = load("res://scripts/core/game_state.gd").new()
	state.progress = load("res://scripts/core/progress.gd").new()
	state.save_dir = _dir
	add_child_autofree(state.progress)
	add_child_autofree(state)  # _ready charge la sauvegarde
	return state


func test_progress_and_rewards_survive_relaunch() -> void:
	var first: Node = _new_state()
	first.progress.apply_results([_result("chapeau", true, 1)], "fix_label", "2026-12-14", "s1")
	first.add_reward("casquette")
	first.save_all()

	var second: Node = _new_state()  # « relancement »
	assert_eq(int(second.progress.get_record("chapeau")["box"]), 1)  # JSON rend des nombres à virgule
	assert_eq(second.progress.get_record("chapeau")["next_review"], "2026-12-17")
	assert_eq(second.rewards, ["casquette"] as Array[String])


func test_no_save_starts_empty() -> void:
	var state: Node = _new_state()
	assert_true(state.progress.words.is_empty())
	assert_true(state.rewards.is_empty())
	assert_true(state.history().is_empty())


func test_finished_rounds_are_kept_in_history() -> void:
	var state: Node = _new_state()
	var plan := SessionPlan.new()
	plan.date = "2026-12-14"
	plan.role = "facteur"
	plan.seed = 7
	state.finish_round(plan, "2026-W51", [_result("chapeau", true, 1), _result("table", false, 3)], 600.0, 30.0)
	plan.date = "2026-12-16"
	state.finish_round(plan, "2026-W51", [_result("chapeau", true, 2)], 500.0, 0.0)

	var relaunched: Node = _new_state()
	var rounds: Array[Dictionary] = relaunched.history()
	assert_eq(rounds.size(), 2)
	assert_eq(rounds[0]["date"], "2026-12-14")
	assert_eq(rounds[0]["words"], ["chapeau", "table"])
	assert_eq(rounds[0]["results"].size(), 2)
	assert_eq(rounds[0]["results"][1]["success"], false)
	assert_eq(rounds[1]["date"], "2026-12-16")


func test_finish_round_also_saves_progress() -> void:
	var state: Node = _new_state()
	var results: Array = [_result("chapeau", true, 1)]
	state.progress.apply_results(results, "fix_label", "2026-12-14", "s1")
	state.finish_round(SessionPlan.new(), "w", results, 1.0, 0.0)
	assert_eq(_new_state().progress.get_record("chapeau")["stage"], "hear")
	assert_eq(int(_new_state().progress.get_record("chapeau")["box"]), 1)


func test_corrupt_files_do_not_crash() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var f := FileAccess.open(_dir.path_join(SaveStore.PROGRESS_FILE), FileAccess.WRITE)
	f.store_string("{pas du json")
	f.close()
	f = FileAccess.open(_dir.path_join(SaveStore.HISTORY_FILE), FileAccess.WRITE)
	f.store_string("n'importe quoi\n{\"date\":\"2026-12-14\"}\n")
	f.close()
	var state: Node = _new_state()
	assert_true(state.progress.words.is_empty())
	assert_eq(state.history().size(), 1)
