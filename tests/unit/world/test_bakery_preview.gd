extends GutTest
## #158 : la scène d'aperçu montre la boulangerie par la caméra du plan, avec un vrai exercice dans le cadre.

var preview: Node3D


func before_each() -> void:
	preview = load("res://scenes/places/bakery_preview.tscn").instantiate() as Node3D
	add_child_autofree(preview)
	await wait_frames(3)


func test_the_camera_sits_on_the_shot_with_the_same_fov() -> void:
	assert_true(preview.camera.current, "une caméra active (sinon l'écran est vide)")
	assert_true(preview.camera.global_transform.is_equal_approx(preview.bakery.shot()), "la caméra est sur Shot")
	assert_eq(preview.camera.fov, preview.bakery.fov)


func test_a_real_exercise_is_anchored_in_the_exercise_frame() -> void:
	var frame: Rect2 = preview.bakery.exercise_frame
	assert_eq(preview.host.anchor_left, frame.position.x)
	assert_eq(preview.host.anchor_right, frame.end.x)
	var screen: Control = preview.screen
	assert_not_null(screen)
	assert_eq(screen.get_parent(), preview.host, "l'écran de l'exercice est dans le cadre")
	assert_not_null(preview.exercise.question, "l'exercice est lancé")
	assert_false(preview.exercise.question.is_empty(), "avec une vraie question")
