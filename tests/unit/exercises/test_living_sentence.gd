extends GutTest

const LivingSentenceScene := preload("res://scenes/exercises/living_sentence/living_sentence.gd")

var exercise: LivingSentenceScene
var place: PlaceSet
var spoken: Array[String] = []
var items: Array[Dictionary]


func before_each() -> void:
	spoken.clear()
	items = LivingSentence.items_from_rule(RuleCatalog.load_rule("etre_avoir_present"))
	place = PlaceSets.scene_for("HouseA").instantiate() as PlaceSet
	add_child_autofree(place)
	exercise = ExerciseRegistry.create_default().instantiate(LivingSentence.TEMPLATE) as LivingSentenceScene
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	exercise.admiring_seconds = 0.0
	add_child_autofree(exercise)
	exercise.performs_in(place)
	watch_signals(exercise)


func _start(played: Array) -> void:
	exercise.start(ExerciseRequest.new(LivingSentence.TEMPLATE, played, 0, null, 1))


func test_the_figure_waits_alone_and_the_clue_is_read_aloud() -> void:
	_start([items[0]])
	assert_eq(exercise.figure.shown, LivingFigure.ALONE)
	assert_string_contains(spoken[0], items[0]["clue"])


func test_the_right_verb_transforms_the_figure_and_reads_the_whole_sentence() -> void:
	_start([items[1]])
	exercise.choose(items[1]["answer"])
	assert_eq(exercise.figure.shown, "etre")
	assert_string_contains(spoken[-1], "Elle est un gâteau.")
	assert_signal_emitted(exercise, "finished")


func test_the_wrong_verb_plays_what_it_says_then_the_figure_comes_back_for_another_try() -> void:
	_start([items[0]])
	var seen: Array[String] = []
	exercise.speaker = func(text: String) -> void:
		spoken.append(text)
		seen.append(exercise.figure.shown)
	exercise.choose(items[0]["decoys"][0])
	assert_eq(seen, ["etre", LivingFigure.ALONE] as Array[String])
	assert_string_contains(spoken[1], "Elle est un gâteau.")
	assert_string_contains(spoken[2], items[0]["clue"])
	assert_string_contains(spoken[2], items[0]["hint"])
	assert_signal_not_emitted(exercise, "finished")
	exercise.choose(items[0]["answer"])
	assert_signal_emitted(exercise, "finished")


func test_the_next_scene_waits_until_the_child_has_admired_the_picture() -> void:
	exercise.admiring_seconds = 0.3
	_start([items[0], items[3]])
	exercise.choose(items[0]["answer"])
	assert_eq(exercise.figure.shown, "avoir")
	await wait_seconds(0.8)
	assert_eq(exercise.figure.figure, items[3]["figure"])
	assert_eq(exercise.figure.shown, LivingFigure.ALONE)


func test_the_picture_changes_even_while_the_figure_jumps_for_joy() -> void:
	exercise.admiring_seconds = 1.0
	_start([items[0], items[3]])
	await wait_seconds(0.7)
	exercise.choose(items[0]["answer"])
	await wait_seconds(0.7)
	var card: MeshInstance3D = exercise.figure.get_child(0) as MeshInstance3D
	var painting: Texture2D = ((card.mesh as QuadMesh).material as ShaderMaterial).get_shader_parameter(&"painting")
	assert_eq(painting.resource_path, LivingFigure.PAINTING_PATH % ["farine", "avoir"])
