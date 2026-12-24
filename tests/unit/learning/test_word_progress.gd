extends GutTest
## P1-10 : la fiche d'un mot évolue avec les résultats d'exercice (docs/02 « Progression par mot »).

const DAY: String = "2026-12-14"


func _result(id: String, success: bool, attempts: int) -> ExerciseResult:
	var r := ExerciseResult.new()
	r.item_id = id
	r.success = success
	r.attempts = attempts
	return r


func test_history_entry_carries_the_wrong_answers() -> void:
	var r: ExerciseResult = _result("chapeau", true, 2)
	r.wrong.append("chapo")
	var rec: Dictionary = WordProgress.apply_result(WordProgress.new_record(DAY), r, "fix_label", DAY, "s1")
	assert_eq(rec["history"][0]["wrong"], ["chapo"])
	assert_eq(r.to_dict()["wrong"], ["chapo"])
	assert_eq(_result("chapeau", true, 1).to_dict()["wrong"], [])


func test_new_record_starts_at_hear() -> void:
	var rec: Dictionary = WordProgress.new_record(DAY)
	assert_eq(rec["stage"], "hear")
	assert_eq(rec["box"], 0)
	assert_eq(rec["help_level"], 0)
	assert_eq(rec["next_review"], DAY)


func test_first_try_success_raises_box_and_logs_history() -> void:
	var rec: Dictionary = WordProgress.apply_result(WordProgress.new_record(DAY), _result("chapeau", true, 1), "fix_label", DAY, "s1")
	assert_eq(rec["box"], 1)
	assert_eq(rec["next_review"], "2026-12-17", "boîte 1 : revoir dans 3 jours")
	assert_eq(rec["streak_first_try"], 1)
	assert_eq(rec["history"], [{"date": DAY, "template": "fix_label", "success": true, "attempts": 1, "wrong": []}])


func test_two_first_try_successes_in_two_rounds_advance_stage() -> void:
	var rec: Dictionary = WordProgress.new_record(DAY)
	rec["help_level"] = 2
	WordProgress.apply_result(rec, _result("chapeau", true, 1), "find_address", DAY, "s1")
	WordProgress.apply_result(rec, _result("chapeau", true, 1), "find_address", DAY, "s1")
	assert_eq(rec["stage"], "hear", "deux réussites dans la même tournée ne suffisent pas")
	WordProgress.apply_result(rec, _result("chapeau", true, 1), "find_address", "2026-12-16", "s2")
	assert_eq(rec["stage"], "recognize")
	assert_eq(rec["help_level"], 1, "l'aide baisse d'un cran en montant d'étape")
	assert_eq(rec["streak_first_try"], 0)


func test_failure_lowers_box_raises_help_and_resets_streak() -> void:
	var rec: Dictionary = WordProgress.new_record(DAY)
	rec["box"] = 3
	rec["streak_first_try"] = 1
	rec["streak_sessions"] = ["s1"]
	WordProgress.apply_result(rec, _result("chapeau", false, 3), "fix_label", DAY, "s2")
	assert_eq(rec["box"], 2)
	assert_eq(rec["help_level"], 1)
	assert_eq(rec["streak_first_try"], 0)
	assert_eq(rec["next_review"], "2026-12-21", "boîte 2 : revoir dans 7 jours")


func test_success_after_retries_changes_nothing_but_history() -> void:
	var rec: Dictionary = WordProgress.new_record(DAY)
	rec["box"] = 2
	WordProgress.apply_result(rec, _result("chapeau", true, 2), "fix_label", DAY, "s1")
	assert_eq(rec["box"], 2)
	assert_eq(rec["help_level"], 0)
	assert_eq(rec["streak_first_try"], 0)
	assert_eq(rec["history"].size(), 1)


func test_bounds_are_kept() -> void:
	var rec: Dictionary = WordProgress.new_record(DAY)
	for i in 5:
		WordProgress.apply_result(rec, _result("chapeau", false, 3), "fix_label", DAY, "s%d" % i)
	assert_eq(rec["box"], 0)
	assert_eq(rec["help_level"], 3)
	rec["stage"] = "mastered"
	for i in 8:
		WordProgress.apply_result(rec, _result("chapeau", true, 1), "fix_label", DAY, "t%d" % i)
	assert_eq(rec["stage"], "mastered")
	assert_eq(rec["box"], 4)


func test_progress_autoload_updates_each_word_from_results() -> void:
	var progress: Node = load("res://scripts/core/progress.gd").new()
	autofree(progress)
	progress.apply_results([_result("chapeau", true, 1), _result("gateau", false, 3)], "fix_label", DAY, "s1")
	assert_eq(progress.get_record("chapeau")["box"], 1)
	assert_eq(progress.get_record("gateau")["help_level"], 1)
	progress.apply_results([_result("chapeau", true, 1)], "fix_label", "2026-12-16", "s2")
	assert_eq(progress.get_record("chapeau")["stage"], "recognize")
	assert_eq(progress.to_dict()["words"].keys().size(), 2)
