extends GutTest

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const PLACES: Array[String] = ["PostOffice", "HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
const STRIDE: float = 0.3
const LONGEST_WALK_STRIDES: int = 450
const AT_THE_DOOR: float = 1.2

var world: Node3D
var postman: Postman


func before_each() -> void:
	var root: Node = SCENE.instantiate()
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare")
	postman = world.get_node("Postman")
	postman.set_physics_process(false)
	await wait_physics_frames(3)


func _door(place: String) -> Vector3:
	return (world.find_child(place, true, false) as Building).door().global_position


func _strides_following_the_bird(ways: WalkingWays, from: Vector3, to: Vector3) -> int:
	postman.global_position = from
	for stride: int in LONGEST_WALK_STRIDES:
		if Vector2(to.x - postman.global_position.x, to.z - postman.global_position.z).length() < AT_THE_DOOR:
			return stride
		var step: Vector3 = ways.heading(postman.global_position, to) * STRIDE
		var bump: KinematicCollision3D = postman.move_and_collide(step)
		if bump != null:
			postman.move_and_collide(bump.get_remainder().slide(bump.get_normal()))
	return -1


func test_a_child_who_only_follows_the_bird_reaches_every_door_from_every_door() -> void:
	var ways := WalkingWays.new(postman.get_world_3d(), postman, (world as SquareDressing).ground.is_water)
	for start: String in PLACES:
		for place: String in PLACES:
			if start != place:
				assert_ne(_strides_following_the_bird(ways, _door(start), _door(place)), -1, "de %s à %s, arrêté en %s" % [start, place, postman.global_position])


func test_the_bird_goes_around_the_farm_instead_of_through_it() -> void:
	var ways := WalkingWays.new(postman.get_world_3d(), postman, (world as SquareDressing).ground.is_water)
	var behind_the_farm: Vector3 = _door("HouseE") + Vector3(0.0, 0.0, -9.0)
	assert_lt(ways.heading(behind_the_farm, _door("HouseE")).dot(Vector3.BACK), 0.9)


func test_the_bird_flies_straight_to_the_door_when_nothing_stands_between() -> void:
	var ways := WalkingWays.new(postman.get_world_3d(), postman, (world as SquareDressing).ground.is_water)
	assert_gt(ways.heading(_door("HouseA") + Vector3(0.0, 0.0, 4.0), _door("HouseA")).dot(Vector3.FORWARD), 0.99)
