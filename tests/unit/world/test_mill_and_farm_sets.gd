extends GutTest

const TURN_TIME: float = 0.5


func _place(building: String) -> PlaceSet:
	var place: PlaceSet = PlaceSets.scene_for(building).instantiate() as PlaceSet
	add_child_autofree(place)
	return place


func _meshes(place: PlaceSet) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for node: Node in place.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	return meshes


func _names(place: PlaceSet, pattern: String) -> Array[Node]:
	return place.find_children(pattern, "", true, false)


func _flat_untextured_parts(place: PlaceSet) -> Array[String]:
	var flat: Array[String] = []
	for mesh: MeshInstance3D in _meshes(place):
		if mesh.name == &"Sky":
			continue
		if not mesh.material_override is ShaderMaterial:
			flat.append(str(place.get_path_to(mesh)))
	return flat


func test_the_mill_is_a_stone_house_beside_a_water_wheel_on_a_stream_not_a_windmill() -> void:
	var mill: PlaceSet = _place("HouseD")
	for part: String in ["House/Walls", "House/Roof", "House/Door", "Wheel", "Stream"]:
		assert_not_null(mill.get_node_or_null(part), part)
	assert_eq(_names(mill, "Sack*").size(), 4, "des sacs de farine")
	var wheel: Node3D = mill.get_node("Wheel")
	var stream: MeshInstance3D = mill.get_node("Stream")
	assert_lt(absf(wheel.global_position.z - stream.global_position.z), 1.0, "la roue plonge dans le ruisseau")
	assert_between(wheel.global_position.x, stream.global_position.x - 3.0, stream.global_position.x + 3.0, "la roue est sur le ruisseau")
	var door: Node3D = mill.get_node("House/Door")
	for sack: Node in _names(mill, "Sack*"):
		assert_lt(door.global_position.distance_to((sack as Node3D).global_position), 2.0, "%s est près de la porte" % sack.name)


func test_the_mill_wheel_turns_and_the_water_flows() -> void:
	var mill: MillSet = _place("HouseD") as MillSet
	var wheel: Node3D = mill.get_node("Wheel")
	var stream: MeshInstance3D = mill.get_node("Stream")
	var water: ShaderMaterial = stream.material_override as ShaderMaterial
	var angle_before: float = wheel.rotation.z
	var flow_before: float = water.get_shader_parameter(&"flow_time")
	mill._process(TURN_TIME)
	assert_ne(wheel.rotation.z, angle_before, "la roue tourne")
	assert_gt(float(water.get_shader_parameter(&"flow_time")), flow_before, "l'eau coule")


func test_the_farm_is_a_farmyard_with_a_barn_hay_a_fence_hens_and_a_cow() -> void:
	var farm: PlaceSet = _place("HouseE")
	for part: String in ["Barn/Walls", "Barn/DoorLeft", "Barn/DoorRight", "Fence", "Cow"]:
		assert_not_null(farm.get_node_or_null(part), part)
	assert_gte(_names(farm, "HayBale*").size(), 3, "des bottes de foin")
	var hens: Array[Node] = _names(farm, "Hen?")
	assert_gte(hens.size(), 3, "des poules")
	for hen: Node in hens:
		assert_not_null(hen.get_node_or_null("Comb"), "%s a une crête" % hen.name)
		assert_not_null(hen.get_node_or_null("Beak"), "%s a un bec" % hen.name)


func test_no_part_of_the_mill_or_the_farm_is_a_flat_untextured_shape(building: String = use_parameters(["HouseD", "HouseE"])) -> void:
	var place: PlaceSet = _place(building)
	assert_eq(_flat_untextured_parts(place), [] as Array[String], "%s : chaque forme est peinte ou animée" % place.name)
