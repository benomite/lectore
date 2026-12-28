extends GutTest

const RULE_PATH: String = "res://data/rules/pluriel_s_x.json"
const SPACE_PRESSES: int = 30

var exercise: Exercise


func before_each() -> void:
	exercise = ExerciseRegistry.create_default().instantiate("parcel_count")
	exercise.set(&"speaker", func(_text: String) -> void: pass)
	add_child_autofree(exercise)


func _items() -> Array:
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))
	return PluralChoice.items_from_rule(rule).slice(0, 3)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)


func _wrong_answers() -> int:
	var count: int = 0
	for result: ExerciseResult in exercise.results():
		count += result.wrong.size()
	return count


func _answered_items() -> int:
	var count: int = 0
	for result: ExerciseResult in exercise.results():
		if result.attempts > 0 or not result.wrong.is_empty():
			count += 1
	return count


func test_space_pressed_quickly_through_a_fresh_round_answers_nothing() -> void:
	exercise.start(ExerciseRequest.new("parcel_count", _items(), 0, null, 4))
	for i: int in SPACE_PRESSES:
		_press(&"interact")
		_press(&"ui_accept")
		await get_tree().process_frame
	assert_eq(_wrong_answers(), 0, "aucune réponse fausse comptée")
	assert_eq(_answered_items(), 0, "aucune réponse donnée sans que l'enfant ait pointé")


func test_pointing_inside_the_half_second_still_refuses_the_confirmation() -> void:
	exercise.start(ExerciseRequest.new("parcel_count", _items(), 0, null, 4))
	_press(&"ui_right")
	_press(&"interact")
	await get_tree().process_frame
	assert_eq(_answered_items(), 0, "la demi-seconde d'apparition ne répond pas")


func test_pointing_then_confirming_after_the_half_second_answers() -> void:
	exercise.start(ExerciseRequest.new("parcel_count", _items(), 0, null, 4))
	_press(&"ui_right")
	await get_tree().create_timer(AnswerGate.SETTLE_MS / 1000.0 + 0.1).timeout
	_press(&"interact")
	await get_tree().process_frame
	assert_eq(_answered_items(), 1, "pointé puis validé : la réponse est donnée")


func test_each_new_item_closes_the_gate_again() -> void:
	exercise.start(ExerciseRequest.new("parcel_count", _items(), 0, null, 4))
	_press(&"ui_right")
	await get_tree().create_timer(AnswerGate.SETTLE_MS / 1000.0 + 0.1).timeout
	_press(&"interact")
	await get_tree().process_frame
	var answered: int = _answered_items()
	for i: int in SPACE_PRESSES:
		_press(&"interact")
		await get_tree().process_frame
	assert_eq(_answered_items(), answered, "un Space seul ne répond pas à l'item suivant")


func test_mouse_or_stick_counts_as_pointing() -> void:
	var gate := AnswerGate.new()
	autofree(gate)
	gate.close_until_pointed()
	var confirm := InputEventAction.new()
	confirm.action = &"interact"
	confirm.pressed = true
	assert_true(gate.refuses(confirm), "rien n'a été visé")
	assert_false(gate.refuses(InputEventMouseMotion.new()), "la souris vise")
	var stick := InputEventAction.new()
	stick.action = &"move_left"
	stick.pressed = true
	assert_false(gate.refuses(stick), "le stick vise")
