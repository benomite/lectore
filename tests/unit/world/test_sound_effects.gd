extends GutTest
## #64 : les pas du facteur, et la bonne et la mauvaise réponse d'un exercice (effets sonores).

const POSTMAN: PackedScene = preload("res://scenes/player/postman.tscn")
const FakeExercise := preload("res://tests/fixtures/exercises/fake_exercise.gd")

var sound: Node


func before_each() -> void:
	sound = get_node("/root/Sound")
	sound.played.clear()


func _postman(direction: Vector3) -> Postman:
	var postman: Postman = POSTMAN.instantiate() as Postman
	postman.controlled = false
	postman.walk_direction = direction
	add_child_autofree(postman)
	return postman


func _exercise() -> FakeExercise:
	var exercise := FakeExercise.new()
	add_child_autofree(exercise)
	exercise.start(ExerciseRequest.new("fake", ["chapeau"], 1, null, 42))
	return exercise


func test_the_postman_makes_footsteps_while_walking() -> void:
	_postman(Vector3(1, 0, 0))
	await wait_physics_frames(75)  # ~1,25 s à 3,5 m/s : plus de trois foulées
	assert_gt(sound.played.count(&"step"), 2, "un pas à chaque foulée")
	assert_lt(sound.played.count(&"step"), 8, "pas une mitraillette")


func test_the_postman_standing_still_makes_no_step() -> void:
	_postman(Vector3.ZERO)
	await wait_physics_frames(75)
	assert_eq(sound.played.count(&"step"), 0, "à l'arrêt, le silence")


func test_a_right_answer_is_cheerful() -> void:
	var exercise: FakeExercise = _exercise()
	await exercise.answer("chapeau", true)
	assert_eq(sound.played, [&"right"] as Array[StringName])


func test_a_wrong_answer_is_a_funny_boing_then_the_right_one_cheers() -> void:
	var exercise: FakeExercise = _exercise()
	await exercise.answer("chapeau", false)
	assert_eq(sound.played, [&"wrong"] as Array[StringName], "une erreur : le « boing », rien d'autre")
	await exercise.answer("chapeau", true)
	assert_eq(sound.played, [&"wrong", &"right"] as Array[StringName], "puis la réussite fait la fête")


func test_failing_every_try_never_plays_a_cheer_nor_anything_harsh() -> void:
	var exercise: FakeExercise = _exercise()
	for attempt in RetryFlow.DEFAULT_MAX_ATTEMPTS:
		await exercise.answer("chapeau", false)
	await exercise.confirm_answer("chapeau")
	assert_eq(sound.played.count(&"right"), 0, "réponse montrée : pas de fausse fête")
	for played: StringName in sound.played:
		assert_eq(played, &"wrong", "seul le « boing » drôle")
