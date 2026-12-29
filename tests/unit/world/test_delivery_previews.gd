extends GutTest
## #158, #259 : chaque aperçu de livraison montre le pas de porte de sa maison dans le vrai village, par la
## caméra du village, avec un vrai exercice lancé dans son cadre.

const PREVIEWS: Dictionary = {
	"res://scenes/places/bakery_preview.tscn": "HouseA",
	"res://scenes/places/riverside_preview.tscn": "HouseB",
	"res://scenes/places/garden_preview.tscn": "HouseC",
	"res://scenes/places/mill_preview.tscn": "HouseD",
	"res://scenes/places/farm_preview.tscn": "HouseE",
	"res://scenes/places/library_preview.tscn": "HouseF",
	"res://scenes/places/letter_preview.tscn": "HouseA",
}


func test_each_preview_shows_its_doorstep_in_the_village_with_a_real_exercise_in_the_frame(path: String = use_parameters(PREVIEWS.keys())) -> void:
	var preview: Control = load(path).instantiate() as Control
	add_child_autofree(preview)
	await wait_process_frames(3)
	var doorstep: Doorstep = preview.get(&"doorstep")
	var house: Building = preview.find_child(PREVIEWS[path], true, false) as Building
	assert_eq(doorstep.global_position, house.door().global_position, "devant la porte de la maison")
	assert_not_null(preview.find_child("PostOfficeSquare", true, false), "dans le vrai village")
	var camera: GuidedCamera = preview.get(&"camera")
	assert_true(camera.current, "la caméra du village")
	assert_true(camera.global_transform.is_equal_approx(doorstep.shot()), "posée sur le plan du lieu")
	assert_eq(camera.fov, Doorstep.FOV)
	var host: Control = preview.get(&"host")
	var frame: Rect2 = ExerciseFrame.LETTER_PAGE if preview.get(&"letter_page") else Doorstep.EXERCISE_FRAME
	assert_eq(host.anchor_left, frame.position.x, "l'exercice est dans son cadre")
	assert_eq(host.anchor_right, frame.end.x)
	var exercise: Exercise = preview.get(&"exercise")
	assert_eq(exercise.get_parent(), host)
	assert_not_null(exercise.request, "l'exercice est lancé")
