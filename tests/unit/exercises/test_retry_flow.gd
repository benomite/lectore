extends GutTest
## La séquence non punitive de l'erreur (docs/01 « L'erreur ») fait partie du contrat.

const S := RetryFlow.Step


func test_first_try_success_ends_the_item() -> void:
	var flow := RetryFlow.new()
	assert_eq(flow.on_answer(true), [S.DONE] as Array[RetryFlow.Step])
	assert_true(flow.done)
	assert_true(flow.solved)
	assert_eq(flow.attempts, 1)


func test_error_before_last_attempt_reacts_rereads_hints_then_retries() -> void:
	var flow := RetryFlow.new()
	var steps := flow.on_answer(false)
	assert_eq(steps, [S.REACT, S.REREAD, S.HINT, S.RETRY] as Array[RetryFlow.Step],
		"une erreur : réaction drôle, mot relu, indice, nouvel essai — dans cet ordre")
	assert_false(flow.done, "une erreur ne fait jamais perdre : l'item continue")


func test_default_is_three_attempts() -> void:
	assert_eq(RetryFlow.DEFAULT_MAX_ATTEMPTS, 3)
	var flow := RetryFlow.new()
	flow.on_answer(false)
	flow.on_answer(false)
	var steps := flow.on_answer(false)
	assert_eq(steps, [S.REACT, S.REREAD, S.SHOW_ANSWER, S.CONFIRM] as Array[RetryFlow.Step],
		"au 3e essai raté, la bonne réponse est montrée et l'enfant la valide")


func test_shown_answer_ends_on_a_success_validated_by_the_child() -> void:
	var flow := RetryFlow.new(2)
	flow.on_answer(false)
	flow.on_answer(false)
	assert_true(flow.awaiting_confirmation)
	assert_false(flow.done, "l'item ne finit pas sur l'échec")
	assert_eq(flow.on_answer(true), [] as Array[RetryFlow.Step],
		"tant que la réponse est montrée, on attend la validation, pas un nouvel essai")
	assert_push_error("attend sa validation")
	assert_eq(flow.on_confirmed(), [S.DONE] as Array[RetryFlow.Step])
	assert_true(flow.done)
	assert_false(flow.solved, "le mot n'est pas compté comme réussi seul")
	assert_eq(flow.attempts, 2)


func test_success_after_errors_counts_attempts() -> void:
	var flow := RetryFlow.new()
	flow.on_answer(false)
	assert_eq(flow.on_answer(true), [S.DONE] as Array[RetryFlow.Step])
	assert_true(flow.solved)
	assert_eq(flow.attempts, 2)


func test_confirm_without_shown_answer_is_refused() -> void:
	var flow := RetryFlow.new()
	assert_eq(flow.on_confirmed(), [] as Array[RetryFlow.Step])
	assert_push_error("aucune réponse n'est montrée")
	assert_false(flow.done)


func test_max_attempts_is_at_least_one() -> void:
	assert_eq(RetryFlow.new(0).max_attempts, 1)
