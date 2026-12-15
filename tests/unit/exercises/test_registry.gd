extends GutTest
## Les gabarits se trouvent par id dans le registre.

const FAKE := "res://tests/fixtures/exercises/fake_exercise.gd"
const NOT_AN_EXERCISE := "res://tests/fixtures/exercises/not_an_exercise.gd"

var registry: ExerciseRegistry


func before_each() -> void:
	registry = ExerciseRegistry.new()


func test_template_is_found_by_id() -> void:
	assert_true(registry.register("fake", FAKE, PackedStringArray(["hear", "recognize"])))
	assert_true(registry.has("fake"))
	assert_false(registry.has("other"))
	assert_eq(registry.ids(), PackedStringArray(["fake"]))
	assert_eq(registry.path_of("fake"), FAKE)
	assert_eq(registry.stages_of("fake"), PackedStringArray(["hear", "recognize"]))


func test_instantiate_by_id_then_start_from_request_returns_results() -> void:
	registry.register("fake", FAKE, PackedStringArray(["hear"]))
	var request := ExerciseRequest.new("fake", ["chapeau"])
	var exercise := registry.instantiate(request.template_id)
	assert_not_null(exercise)
	assert_true(exercise is Exercise)
	add_child_autofree(exercise)
	watch_signals(exercise)
	exercise.start(request)
	await exercise.answer("chapeau", true)
	assert_signal_emitted(exercise, "finished")
	assert_true(exercise.results()[0].success)


func test_ids_for_stage() -> void:
	registry.register("b", FAKE, PackedStringArray(["rebuild"]))
	registry.register("a", FAKE, PackedStringArray(["recognize", "rebuild"]))
	registry.register("c", FAKE, PackedStringArray(["hear"]))
	assert_eq(registry.ids_for_stage("rebuild"), PackedStringArray(["a", "b"]))
	assert_eq(registry.ids_for_stage("write"), PackedStringArray())


func test_unknown_id_gives_null() -> void:
	assert_null(registry.instantiate("nope"))
	assert_push_error("gabarit inconnu")


func test_duplicate_id_is_refused() -> void:
	registry.register("fake", FAKE, PackedStringArray())
	assert_false(registry.register("fake", NOT_AN_EXERCISE, PackedStringArray()))
	assert_push_error("déjà enregistré")
	assert_eq(registry.path_of("fake"), FAKE)


func test_unknown_stage_is_refused() -> void:
	assert_false(registry.register("fake", FAKE, PackedStringArray(["fly"])))
	assert_push_error("étape inconnue")
	assert_false(registry.has("fake"))


func test_non_exercise_target_gives_null() -> void:
	registry.register("bad", NOT_AN_EXERCISE, PackedStringArray())
	assert_null(registry.instantiate("bad"))
	assert_push_error("ne mène pas à un Exercise")


func test_default_registry_entries_are_valid_exercises() -> void:
	var default_registry := ExerciseRegistry.create_default()
	assert_eq(default_registry.ids().size(), ExerciseRegistry.TEMPLATES.size(),
		"chaque ligne de ExerciseRegistry.TEMPLATES doit s'enregistrer (id unique, étapes connues)")
	for id: String in default_registry.ids():
		var exercise := default_registry.instantiate(id)
		assert_not_null(exercise, "« %s » : son chemin doit mener à une scène dont la racine étend Exercise" % id)
		if exercise != null:
			exercise.free()
	pass_test("registre par défaut vérifié")
