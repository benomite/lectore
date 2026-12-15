extends GutTest
## Un gabarit se démarre depuis un ExerciseRequest et rend ses ExerciseResult.

const FakeExercise := preload("res://tests/fixtures/exercises/fake_exercise.gd")

var exercise: FakeExercise


func before_each() -> void:
	exercise = FakeExercise.new()
	add_child_autofree(exercise)
	watch_signals(exercise)


func _request(items: Array, max_attempts: int = 3) -> ExerciseRequest:
	var request := ExerciseRequest.new("fake", items, 1, null, 42)
	request.max_attempts = max_attempts
	return request


func test_request_carries_the_contract_fields() -> void:
	var request := ExerciseRequest.new("fix_label", ["chapeau", {"id": "bateau"}], 9, {"who": "x"}, 7)
	assert_eq(request.template_id, "fix_label")
	assert_eq(request.item_ids(), PackedStringArray(["chapeau", "bateau"]))
	assert_eq(request.help_level, 3, "le niveau d'aide reste entre 0 et 3")
	assert_eq(request.context, {"who": "x"})
	assert_eq(request.seed, 7)
	assert_eq(request.max_attempts, RetryFlow.DEFAULT_MAX_ATTEMPTS)


func test_start_then_success_returns_a_result() -> void:
	exercise.start(_request(["chapeau"]))
	assert_eq(exercise.calls, PackedStringArray(["start"]))
	assert_signal_not_emitted(exercise, "finished")

	await exercise.answer("chapeau", true)

	assert_signal_emitted(exercise, "finished")
	var results: Array = get_signal_parameters(exercise, "finished")[0]
	assert_eq(results.size(), 1)
	var result: ExerciseResult = results[0]
	assert_eq(result.item_id, "chapeau")
	assert_true(result.success)
	assert_eq(result.attempts, 1)
	assert_eq(result.help_used, [] as Array[String])
	assert_true(result.duration_s >= 0.0)


func test_error_plays_the_never_punish_sequence_in_order() -> void:
	exercise.start(_request(["chapeau"]))
	await exercise.answer("chapeau", false)
	assert_eq(exercise.calls, PackedStringArray([
		"start", "react:chapeau", "reread:chapeau", "hint:chapeau:1", "retry:chapeau",
	]))
	assert_signal_not_emitted(exercise, "finished", "une erreur ne termine pas l'exercice")

	await exercise.answer("chapeau", true)
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 2)
	assert_eq(result.help_used, ["colored_syllables"] as Array[String])


func test_last_error_shows_the_answer_and_the_child_validates_it() -> void:
	exercise.start(_request(["chapeau"], 2))
	await exercise.answer("chapeau", false)
	await exercise.answer("chapeau", false)
	assert_eq(exercise.calls.slice(5), PackedStringArray([
		"react:chapeau", "reread:chapeau", "show_answer:chapeau", "confirm?:chapeau",
	]))
	assert_signal_not_emitted(exercise, "finished", "on termine toujours sur une réussite, pas sur l'échec")

	await exercise.confirm_answer("chapeau")
	assert_eq(exercise.calls[-1], "done:chapeau")
	assert_signal_emitted(exercise, "finished")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success, "réponse montrée : pas réussi seul")
	assert_eq(result.attempts, 2)
	assert_eq(result.help_used, ["colored_syllables", RetryFlow.ANSWER_SHOWN] as Array[String])


func test_finished_waits_for_every_item_and_keeps_request_order() -> void:
	exercise.start(_request(["chapeau", "bateau"]))
	await exercise.answer("bateau", true)
	assert_signal_not_emitted(exercise, "finished")
	await exercise.answer("chapeau", true)
	assert_signal_emit_count(exercise, "finished", 1)
	var ids: Array = exercise.results().map(func(r: ExerciseResult) -> String: return r.item_id)
	assert_eq(ids, ["chapeau", "bateau"])


func test_unknown_item_is_ignored() -> void:
	exercise.start(_request(["chapeau"]))
	await exercise.answer("inconnu", true)
	assert_push_error("item inconnu")
	assert_signal_not_emitted(exercise, "finished")
