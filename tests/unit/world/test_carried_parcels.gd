extends GutTest

const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")

var postman: Postman


func before_each() -> void:
	var village: Node = VILLAGE.instantiate()
	add_child_autofree(village)
	postman = village.find_child("Postman", true, false) as Postman
	await wait_physics_frames(2)


func _addresses(names: Array[String]) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for who: String in names:
		out.append(PackedStringArray([who, "Le Jardin"]))
	return out


func test_the_next_parcel_to_deliver_is_on_top_and_the_only_one_to_read() -> void:
	postman.parcels().fill(_addresses(["Gaston", "Mila", "Rose"]))
	assert_eq(postman.parcels().parcels().size(), 3)
	assert_eq(postman.parcels().top().spoken_address(), "Gaston. Le Jardin.")
	var readable: Array = postman.parcels().parcels().filter(func(parcel: AddressedParcel) -> bool: return parcel.tag().visible)
	assert_eq(readable, [postman.parcels().top()])


func test_the_pile_gets_lower_with_each_delivery() -> void:
	postman.parcels().fill(_addresses(["Gaston", "Mila"]))
	postman.parcels().drop_the_top()
	assert_eq(postman.parcels().top().address[0], "Mila")
	assert_true(postman.parcels().top().tag().visible)
	postman.parcels().drop_the_top()
	assert_true(postman.parcels().is_empty())


func test_every_address_fits_on_its_tag() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
	for who: Dictionary in ContextPicker.load_characters().values():
		if not lines["places"].has(who["place"]):
			continue
		postman.parcels().fill([PackedStringArray([who["name"], lines["places"][who["place"]]])] as Array[PackedStringArray])
		await wait_process_frames(2)
		var tag: WorldText = postman.parcels().top().tag()
		assert_lt(tag.letters_size().x, tag.sheet.x, who["name"])
		assert_lt(tag.letters_size().y, tag.sheet.y, who["name"])


func test_the_hands_come_forward_around_the_parcel_and_fall_back_without_it() -> void:
	postman.controlled = false
	postman.parcels().fill(_addresses(["Gaston"]))
	await wait_seconds(1.0)
	assert_almost_eq(_share_of_the_arms(), 1.0, 0.05)
	postman.parcels().fill([] as Array[PackedStringArray])
	await wait_seconds(1.0)
	assert_almost_eq(_share_of_the_arms(), 0.0, 0.05)


func _share_of_the_arms() -> float:
	return (postman.character().skeleton().get_node(^"CarryingArms") as CarryingArms)._share


func test_on_the_bike_and_in_the_water_the_parcels_stay_with_the_postman() -> void:
	postman.controlled = false
	postman.parcels().fill(_addresses(["Gaston"]))
	postman.on_bike = true
	await wait_seconds(1.0)
	assert_lt(postman.parcels().position.z, 0.0, "derrière la selle")
	postman.on_bike = false
	postman.swimming = true
	postman.set_physics_process(false)
	for i: int in 60:
		postman._hold_the_parcels(false, 0.05)
	assert_gt(postman.parcels().position.y, 1.0, "au sec, au-dessus de la tête")
