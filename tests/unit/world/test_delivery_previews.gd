extends GutTest
## #158, #259 : chaque aperçu de livraison montre le lieu de sa maison dans le vrai village, par la caméra
## du village posée sur le plan du lieu, avec un vrai exercice lancé dans le cadre du lieu.

const PREVIEWS: Dictionary = {
	"res://scenes/places/bakery_preview.tscn": "res://scenes/places/bakery.tscn",
	"res://scenes/places/riverside_preview.tscn": "res://scenes/places/riverside.tscn",
	"res://scenes/places/garden_preview.tscn": "res://scenes/places/garden.tscn",
	"res://scenes/places/mill_preview.tscn": "res://scenes/places/mill.tscn",
	"res://scenes/places/farm_preview.tscn": "res://scenes/places/farm.tscn",
	"res://scenes/places/library_preview.tscn": "res://scenes/places/library.tscn",
	"res://scenes/places/letter_preview.tscn": "res://scenes/places/bakery.tscn",
}


func test_each_preview_shows_its_place_in_the_village_with_a_real_exercise_in_the_frame(path: String = use_parameters(PREVIEWS.keys())) -> void:
	var preview: Control = load(path).instantiate() as Control
	add_child_autofree(preview)
	await wait_process_frames(3)
	var place: PlaceSet = preview.get(&"place")
	assert_eq(place.scene_file_path, PREVIEWS[path], "le lieu de la maison")
	assert_eq(place.global_position, PlaceSets.ORIGIN, "posé là où la tournée le pose")
	assert_not_null(preview.find_child("PostOfficeSquare", true, false), "dans le vrai village")
	var camera: GuidedCamera = preview.get(&"camera")
	assert_true(camera.current, "la caméra du village")
	assert_true(camera.global_transform.is_equal_approx(place.shot()), "posée sur le plan du lieu")
	assert_eq(camera.fov, place.fov)
	var host: Control = preview.get(&"host")
	var frame: Rect2 = ExerciseFrame.LETTER_PAGE if preview.get(&"letter_page") else place.exercise_frame
	assert_eq(host.anchor_left, frame.position.x, "l'exercice est dans son cadre")
	assert_eq(host.anchor_right, frame.end.x)
	var exercise: Exercise = preview.get(&"exercise")
	assert_eq(exercise.get_parent(), host)
	assert_not_null(exercise.request, "l'exercice est lancé")
