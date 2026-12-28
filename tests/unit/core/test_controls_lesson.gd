extends GutTest
## #339 : les trois contrôles s'essaient un par un, dans l'ordre ; un bouton pressé hors de son tour ne compte pas.


func test_the_controls_come_one_at_a_time_walk_then_action_then_read_aloud() -> void:
	var lesson := ControlsLesson.new()
	assert_eq(lesson.current(), &"move")
	lesson.observe_position(Vector3.ZERO)
	lesson.observe_position(Vector3(ControlsLesson.WALK_DISTANCE + 0.1, 0.0, 0.0))
	assert_eq(lesson.current(), &"interact")
	lesson.press(&"interact")
	assert_eq(lesson.current(), &"read_aloud")
	assert_false(lesson.is_done())
	lesson.press(&"read_aloud")
	assert_true(lesson.is_done())
	assert_eq(lesson.current(), &"")


func test_a_button_pressed_out_of_turn_does_not_count() -> void:
	var lesson := ControlsLesson.new()
	lesson.press(&"interact")
	lesson.press(&"read_aloud")
	assert_eq(lesson.current(), &"move")
	lesson.observe_position(Vector3.ZERO)
	lesson.observe_position(Vector3(ControlsLesson.WALK_DISTANCE + 0.1, 0.0, 0.0))
	lesson.press(&"read_aloud")
	assert_eq(lesson.current(), &"interact")


func test_a_small_step_is_not_walking() -> void:
	var lesson := ControlsLesson.new()
	lesson.observe_position(Vector3.ZERO)
	lesson.observe_position(Vector3(0.3, 0.0, 0.3))
	assert_eq(lesson.current(), &"move")


func test_every_control_has_its_welcome_sentence_and_its_bravo() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
	for action: StringName in ControlsLesson.STEPS:
		assert_ne(str(lines.get("welcome_%s" % action, "")), "", "phrase de %s" % action)
		assert_ne(str(lines.get("welcome_%s_ok" % action, "")), "", "bravo de %s" % action)
