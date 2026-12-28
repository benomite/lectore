extends GutTest

const SCENE: PackedScene = preload("res://scenes/painted_delivery/painted_delivery.tscn")
const WALK_SECONDS: float = 0.1

var _delivery: PaintedDelivery


func before_each() -> void:
	_delivery = SCENE.instantiate() as PaintedDelivery
	add_child_autofree(_delivery)
	_delivery.street.controlled = false


func test_the_postman_never_leaves_the_painted_street() -> void:
	for direction: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		for i: int in 60:
			_delivery.street.walk(direction, WALK_SECONDS)
			assert_true(_delivery.street.is_walkable(_delivery.street.ground))


func test_the_postman_gets_smaller_as_he_walks_down_the_street() -> void:
	assert_lt(_delivery.street.height_at(760.0), _delivery.street.height_at(1000.0))


func test_a_wrong_door_says_who_lives_there_and_the_search_goes_on() -> void:
	var gaston: Dictionary = _door("papi_gaston")
	_delivery.street.door_reached.emit(gaston)
	assert_eq(_delivery.bubble.text, gaston["line"])
	assert_eq(_delivery.step, PaintedDelivery.Step.FIND_DOOR)


func test_the_door_written_on_the_parcel_opens_the_washed_label() -> void:
	await _reach_the_bakery()
	assert_eq(_delivery.step, PaintedDelivery.Step.RESTORE_LABEL)
	assert_not_null(_delivery.washed_label)


func test_a_wrong_piece_explains_the_spelling_and_can_be_tried_again() -> void:
	await _reach_the_bakery()
	await _place("to")
	assert_string_contains(_delivery.bubble.text, "on écrit e, a, u")
	assert_false(_delivery.washed_label.restored)
	await _place("teau")
	assert_true(_delivery.washed_label.restored)


func test_the_restored_word_is_shown_in_coloured_syllables() -> void:
	await _reach_the_bakery()
	await _place("teau")
	assert_eq(_delivery.washed_label.word_label.text, "gâteau")
	assert_true(_delivery.washed_label.word_label.colored_syllables)
	assert_eq(_delivery.step, PaintedDelivery.Step.DONE)


func _reach_the_bakery() -> void:
	_delivery.street.door_reached.emit(_door("mme_farine"))
	await wait_seconds(PaintedDelivery.GREETING_SECONDS + 0.2)


func _place(piece: String) -> void:
	_delivery.washed_label.focus(_delivery.washed_label.pieces().find(piece))
	await _delivery.washed_label.place_focused_piece()


func _door(id: String) -> Dictionary:
	for door: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(PaintedDelivery.DELIVERY_PATH))["doors"]:
		if door["id"] == id:
			return door
	return {}
