extends GutTest
## #340 : la carte de la leçon montre une ligne de plus à chaque étape et la dit à voix haute avec son exemple ;
## `interact` passe à la suite, la dernière étape la referme ; le bouton de lecture relit n'importe quelle ligne.

const RULE_ID: String = "etre_avoir_present"
const NEXT_TEXT: String = "Appuie sur E pour continuer."

var spoken: Array[String] = []
var reader: Node
var card: LessonCard
var closed_count: int = 0


func before_each() -> void:
	spoken.clear()
	closed_count = 0
	reader = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)


func _open(mode: String) -> void:
	card = LessonCard.new()
	card.speaker = func(text: String) -> void: spoken.append(text)
	card.closed.connect(func() -> void: closed_count += 1)
	add_child_autofree(card)
	card.open(RuleLesson.steps(RuleCatalog.load_rule(RULE_ID), mode), NEXT_TEXT)
	await wait_process_frames(2)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	card._unhandled_input(event)


func _press_read_aloud() -> void:
	var event := InputEventAction.new()
	event.action = &"read_aloud"
	event.pressed = true
	reader._unhandled_input(event)


func test_the_first_step_shows_the_first_person_and_says_it_with_its_example() -> void:
	await _open(RuleLesson.FULL)
	assert_true(card.is_open())
	assert_eq(card.heading_text(), "Le verbe être")
	assert_eq(card.line_labels().size(), 1)
	assert_eq(card.line_labels()[0].text, "je suis")
	assert_eq(card.example_text(), "Dans la boulangerie, je suis content.")
	assert_eq(spoken, ["je suis. Dans la boulangerie, je suis content."] as Array[String])
	assert_true(card.shown_texts().has(NEXT_TEXT), "la phrase qui dit comment continuer est écrite")


func test_interact_shows_the_next_person_and_keeps_the_previous_ones() -> void:
	await _open(RuleLesson.FULL)
	_press(&"interact")
	_press(&"interact")
	assert_eq(card.step_index(), 2)
	var shown: Array[String] = []
	for label: WordLabel in card.line_labels():
		shown.append(label.text)
	assert_eq(shown, ["je suis", "tu es", "il est"] as Array[String])
	assert_eq(spoken.back(), "il est. Léon est au bord de la rivière.", "seule la nouvelle personne est dite")


func test_the_second_verb_starts_a_new_page_and_the_last_step_closes_the_lesson() -> void:
	await _open(RuleLesson.FULL)
	for i: int in 6:
		_press(&"interact")
	assert_eq(card.heading_text(), "Le verbe avoir")
	assert_eq(card.line_labels().size(), 1, "la page du verbe avoir repart d'une seule ligne")
	for i: int in 5:
		_press(&"interact")
	assert_true(card.is_open(), "la dernière personne est encore là")
	assert_eq(closed_count, 0)
	_press(&"interact")
	assert_false(card.is_open())
	assert_eq(closed_count, 1)


func test_the_child_can_replay_any_line_with_the_read_aloud_button() -> void:
	await _open(RuleLesson.FULL)
	for i: int in 3:
		_press(&"interact")
	spoken.clear()
	_press_read_aloud()
	assert_eq(spoken, ["nous sommes. Zoé et moi, nous sommes à la poste."] as Array[String], "la ligne en cours est relue")
	card.line_labels()[1].grab_focus()
	_press_read_aloud()
	assert_eq(spoken.back(), "tu es. Zoé, tu es très gentille.", "une ligne d'avant, relue avec son exemple")


func test_the_reminder_shows_its_lines_at_once_and_closes_on_interact() -> void:
	await _open(RuleLesson.REMINDER)
	assert_between(card.line_labels().size(), 2, 3)
	assert_eq(card.example_text(), "")
	assert_eq(spoken.size(), 1, "le rappel est dit en une fois")
	_press(&"interact")
	assert_false(card.is_open())


func test_the_reminder_shows_what_each_verb_does_beside_its_line() -> void:
	await _open(RuleLesson.REMINDER)
	var shown: Array[String] = []
	for painting: Node in card.find_children("Painting", "TextureRect", true, false):
		shown.append((painting as TextureRect).texture.resource_path.get_file())
	assert_eq(shown, ["farine_etre_v1.png", "farine_avoir_v1.png"] as Array[String])


func test_the_lesson_fills_the_page_it_is_given() -> void:
	await _open(RuleLesson.REMINDER)
	assert_almost_eq(card.size, card.get_viewport_rect().size, Vector2.ONE)


func test_cancel_closes_the_lesson_at_any_step() -> void:
	await _open(RuleLesson.FULL)
	_press(&"ui_cancel")
	assert_false(card.is_open())
	assert_eq(closed_count, 1)
