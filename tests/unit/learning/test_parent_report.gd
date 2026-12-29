extends GutTest
## #99 : statut des mots, erreurs typiques et temps de jeu par semaine pour l'écran parent « Suivi ».


func _h(date: String, success: bool, attempts: int = 1, wrong: Array = []) -> Dictionary:
	var entry: Dictionary = {"date": date, "template": "fix_label", "success": success, "attempts": attempts}
	if not wrong.is_empty():
		entry["wrong"] = wrong
	return entry


func _record(stage: String, help: int, history: Array) -> Dictionary:
	return {"stage": stage, "help_level": help, "history": history}


func test_mastered_word_is_acquired_even_with_help_and_failures() -> void:
	var record: Dictionary = _record("mastered", 3, [_h("d1", false), _h("d2", false), _h("d3", false)])
	assert_eq(ParentReport.status_of(record), "acquired")


func test_help_level_two_makes_a_word_resist() -> void:
	assert_eq(ParentReport.status_of(_record("write", 2, [])), "resisting")
	assert_eq(ParentReport.status_of(_record("write", 1, [])), "in_progress")


func test_two_failures_among_the_last_three_make_a_word_resist() -> void:
	var resisting: Array = [_h("d1", true), _h("d2", false), _h("d3", false)]
	assert_eq(ParentReport.status_of(_record("recognize", 0, resisting)), "resisting")
	var one_failure: Array = [_h("d1", false), _h("d2", true), _h("d3", false), _h("d4", true)]
	assert_eq(ParentReport.status_of(_record("recognize", 0, one_failure)), "in_progress", "seules les 3 dernières comptent")
	var old_failures: Array = [_h("d1", false), _h("d2", false), _h("d3", true), _h("d4", true), _h("d5", true)]
	assert_eq(ParentReport.status_of(_record("recognize", 0, old_failures)), "in_progress")


func test_a_word_never_played_is_in_progress_at_stage_hear() -> void:
	var report: Array[Dictionary] = ParentReport.week_words(["chapeau", "gateau"], {"gateau": _record("rebuild", 0, [])})
	assert_eq(report.size(), 2)
	assert_eq(report[0]["id"], "chapeau")
	assert_eq(report[0]["status"], "in_progress")
	assert_eq(report[0]["stage"], "hear")
	assert_eq(report[0]["first_try_dates"], [])
	assert_eq(report[0]["errors"], [])
	assert_eq(report[1]["stage"], "rebuild")


func test_first_try_dates_keep_the_three_latest_successes_first_try_only() -> void:
	var history: Array = [
		_h("2026-12-01", true), _h("2026-12-02", true, 2), _h("2026-12-03", false),
		_h("2026-12-04", true), _h("2026-12-05", true), _h("2026-12-06", true),
	]
	assert_eq(ParentReport.first_try_dates(_record("write", 0, history)), ["2026-12-06", "2026-12-05", "2026-12-04"])
	assert_eq(ParentReport.first_try_dates(_record("write", 0, history.slice(0, 3))), ["2026-12-01"])


func test_typical_errors_are_counted_and_sorted_by_count() -> void:
	var history: Array = [
		_h("d1", false, 2, ["chapo"]),
		_h("d2", false, 3, ["chapaux", "chapo"]),
		_h("d3", true, 1),
	]
	var errors: Array[Dictionary] = ParentReport.typical_errors(_record("write", 0, history))
	assert_eq(errors.size(), 2)
	assert_eq(errors[0], {"answer": "chapo", "count": 2})
	assert_eq(errors[1], {"answer": "chapaux", "count": 1})


func test_missing_wrong_key_counts_as_no_error() -> void:
	var history: Array = [_h("d1", false), _h("d2", true)]
	assert_eq(ParentReport.typical_errors(_record("hear", 0, history)), [])
	assert_eq(ParentReport.typical_errors({}), [])


func test_report_of_one_word_gathers_everything() -> void:
	var history: Array = [_h("d1", false, 2, ["bato"]), _h("d2", false, 2, ["bato"]), _h("d3", true)]
	var report: Dictionary = ParentReport.word_report("bateau", _record("recognize", 0, history))
	assert_eq(report["status"], "resisting")
	assert_eq(report["stage"], "recognize")
	assert_eq(report["first_try_dates"], ["d3"])
	assert_eq(report["errors"], [{"answer": "bato", "count": 2}])


func test_weekly_totals_sum_rounds_and_time_most_recent_week_first() -> void:
	var history: Array = [
		{"week": "2026-W50", "duration_s": 300.0},
		{"week": "2026-W51", "duration_s": 600.5},
		{"week": "2026-W50", "duration_s": 120.0},
		{"week": "2026-W51", "duration_s": 100},
		{"week": "2026-W51"},
	]
	var totals: Array[Dictionary] = ParentReport.weekly_totals(history, "2026-W51")
	assert_eq(totals.size(), 2)
	assert_eq(totals[0], {"week": "2026-W51", "rounds": 3, "duration_s": 700.5})
	assert_eq(totals[1], {"week": "2026-W50", "rounds": 2, "duration_s": 420.0})


func test_the_rule_report_sorts_forms_found_first_try_and_after_a_hint() -> void:
	var rule: Dictionary = RuleCatalog.load_rule("etre_avoir_present")
	var results: Array = [
		{"item_id": "nous_sommes", "success": true, "attempts": 1},
		{"item_id": "tu_as", "success": true, "attempts": 2},
		{"item_id": "vous_etes", "success": false, "attempts": 3},
		{"item_id": "zoe_est_contente", "success": true, "attempts": 1},
		{"item_id": "chapeau", "success": true, "attempts": 1},
		{"item_id": "ils_ont", "success": true, "attempts": 1},
		{"item_id": "ils_ont", "success": true, "attempts": 2},
	]
	var report: Dictionary = ParentReport.rule_report(rule, results)
	assert_eq(report["first_try"], ["nous sommes", "Zoé est contente."] as Array[String], "les mots de la semaine n'y sont pas")
	assert_eq(report["after_hint"], ["tu as", "ils ont"] as Array[String], "un item rejoué compte pour sa dernière fois")
	assert_eq(ParentReport.rule_report({}, results), {"first_try": [] as Array[String], "after_hint": [] as Array[String]})


func test_current_week_is_listed_even_without_a_round() -> void:
	var totals: Array[Dictionary] = ParentReport.weekly_totals([{"week": "2026-W49", "duration_s": 60.0}], "2026-W51")
	assert_eq(totals.size(), 2)
	assert_eq(totals[0], {"week": "2026-W51", "rounds": 0, "duration_s": 0.0})
	assert_eq(totals[1]["week"], "2026-W49")
	assert_eq(ParentReport.weekly_totals([], ""), [])


func test_the_parent_sees_the_verbs_of_the_living_sentences_and_riddles_but_not_the_animal_guessed() -> void:
	var labels: Dictionary = ParentReport.rule_labels(RuleCatalog.load_rule("etre_avoir_present"))
	assert_true(labels.values().has("Elle a un gâteau."))
	assert_true(labels.values().has("J'ai des moustaches."))
	assert_false(labels.values().any(func(label: String) -> bool: return label.contains("C'est le chat")))
