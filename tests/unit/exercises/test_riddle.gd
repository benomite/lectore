extends GutTest

const RiddleScene := preload("res://scenes/exercises/riddle/riddle.gd")

var exercise: RiddleScene
var spoken: Array[String] = []
var items: Array[Dictionary]


func before_each() -> void:
	spoken.clear()
	items = Riddle.items_from_rule(RuleCatalog.load_rule("etre_avoir_present"))
	var place: PlaceSet = PlaceSets.scene_for("HouseA").instantiate() as PlaceSet
	add_child_autofree(place)
	exercise = ExerciseRegistry.create_default().instantiate(Riddle.TEMPLATE) as RiddleScene
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	exercise.admiring_seconds = 0.0
	add_child_autofree(exercise)
	exercise.performs_in(place)
	watch_signals(exercise)


func _start(played: Array) -> void:
	exercise.start(ExerciseRequest.new(Riddle.TEMPLATE, played, 0, null, 1))


func _shown_painting() -> Texture2D:
	var card: MeshInstance3D = exercise.creature.get_child(0) as MeshInstance3D
	return ((card.mesh as QuadMesh).material as ShaderMaterial).get_shader_parameter(&"painting")


func test_the_creature_starts_as_a_shape_of_ink_and_the_sentence_is_read_without_the_answer() -> void:
	_start(items.slice(0, 3))
	assert_eq(exercise.creature.creature, "chat")
	assert_eq(exercise.creature.painted, RiddleCreature.HIDDEN)
	assert_string_contains(spoken[0], items[0]["clue"])
	assert_string_contains(spoken[0], "des moustaches")
	assert_false(spoken[0].contains("J'ai"))


func test_each_right_verb_gives_colours_back_and_the_right_guess_paints_the_whole_animal() -> void:
	_start(items.slice(0, 3))
	var painted: Array[float] = [exercise.creature.painted]
	for item: Dictionary in items.slice(0, 3):
		exercise.choose(item["answer"])
		painted.append(exercise.creature.painted)
	assert_gt(painted[1], painted[0])
	assert_gt(painted[2], painted[1])
	assert_eq(painted[3], RiddleCreature.WHOLE)
	assert_signal_emitted(exercise, "finished")


func test_a_wrong_verb_is_never_written_nor_read_and_the_colours_stay() -> void:
	_start([items[0]])
	exercise.choose("as")
	assert_eq(exercise.creature.painted, RiddleCreature.HIDDEN)
	for line: String in spoken:
		assert_false(line.contains("J'as"), line)
	assert_string_contains(spoken[-1], items[0]["hint"])
	assert_signal_not_emitted(exercise, "finished")


func test_a_wrong_guess_shows_that_animal_for_a_laugh_then_the_hidden_one_comes_back() -> void:
	_start([items[2]])
	var seen: Array[String] = []
	exercise.speaker = func(_text: String) -> void: seen.append(exercise.creature.creature)
	exercise.choose("le hibou")
	assert_eq(seen, ["hibou", "chat"] as Array[String])
	assert_lt(exercise.creature.painted, RiddleCreature.WHOLE)


func test_the_hidden_animal_is_the_one_on_the_card_even_when_the_child_answers_at_once() -> void:
	_start([items[2]])
	exercise.choose("le hibou")
	exercise.choose("le chat")
	assert_eq(_shown_painting().resource_path, RiddleCreature.PAINTING_PATH % "chat")
	assert_signal_emitted(exercise, "finished")


func test_the_shown_answer_waits_for_the_child_to_confirm_it() -> void:
	_start([items[2]])
	while exercise.choice_texts().size() > 1:
		exercise.choose("le hibou" if exercise.choice_texts().has("le hibou") else "l'escargot")
	assert_eq(exercise.creature.creature, "chat")
	assert_signal_not_emitted(exercise, "finished")
	exercise.choose("le chat")
	assert_eq(exercise.creature.painted, RiddleCreature.WHOLE)
	assert_signal_emitted(exercise, "finished")
