extends GutTest
## #161, #347 : aller à chaque lieu fait partie du plaisir. Chaque chemin de la poste à une maison a de quoi
## regarder (rivière et pont vers l'atelier et le moulin, carré de légumes vers la maison verte, boîte aux
## lettres vers la boulangerie), suit les rues du village, reste court (25 s au plus au pas normal du facteur)
## et mène bien à la porte. La caméra suit la marche et le village se charge d'un bloc : pas d'attente entre
## deux lieux.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const HOUSES: Array[String] = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
const MAX_WALK_SECONDS: float = 25.0
const ARRIVED: float = 0.4
const MAX_TRIP_TICKS: int = 2400
const SEEN_FROM_THE_ROUTE: float = 9.0

class GameClock:
	extends Node
	var elapsed: float = 0.0

	func _physics_process(delta: float) -> void:
		elapsed += delta


var root: Control
var world: Node3D
var postman: Postman
var clock: GameClock
var ways: WalkingWays


func before_each() -> void:
	Engine.time_scale = 1.0
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	clock = GameClock.new()
	world.add_child(clock)
	await wait_physics_frames(3)
	ways = WalkingWays.new(postman.get_world_3d(), postman, (world as SquareDressing).ground.is_water)


func _door(building: String) -> Vector3:
	return (world.find_child(building, true, false) as Building).door().global_position


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _follow_the_ways_to(goal: Vector3) -> Array[Vector3]:
	postman.controlled = false
	var footprints: Array[Vector3] = [postman.global_position]
	for tick: int in MAX_TRIP_TICKS:
		if _flat(goal - postman.global_position).length() < ARRIVED:
			postman.walk_direction = Vector3.ZERO
			return footprints
		postman.walk_direction = ways.heading(postman.global_position, goal)
		await wait_physics_frames(1)
		footprints.append(postman.global_position)
	postman.walk_direction = Vector3.ZERO
	return []


func _distance_to(point: Vector3, footprints: Array[Vector3]) -> float:
	var nearest: float = INF
	for footprint: Vector3 in footprints:
		nearest = minf(nearest, _flat(point).distance_to(_flat(footprint)))
	return nearest


func _things_seen(house: String, footprints: Array[Vector3]) -> int:
	return world.get_node("PathDecor/To" + house).get_children().filter(func(thing: Node) -> bool:
		return (thing is VisualInstance3D or thing is PaintedModel) and _distance_to((thing as Node3D).global_position, footprints) < SEEN_FROM_THE_ROUTE).size()


func test_every_door_is_a_short_walk_from_the_post_office_with_something_to_see_on_the_way() -> void:
	var zone: CameraZone = world.get_node("CameraZones/VillageZone") as CameraZone
	var filmed: Vector3 = ((zone.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size * 0.5
	for house: String in HOUSES:
		postman.global_position = _door("PostOffice")
		await wait_physics_frames(2)
		var start: float = clock.elapsed
		var footprints: Array[Vector3] = await _follow_the_ways_to(_door(house))
		var seconds: float = clock.elapsed - start
		assert_false(footprints.is_empty(), "la porte de %s est atteignable depuis la poste" % house)
		gut.p("trajet poste → %s : %.1f s" % [house, seconds])
		assert_lte(seconds, MAX_WALK_SECONDS, "poste → %s : %.1f s" % [house, seconds])
		assert_gt(_things_seen(house, footprints), 0, "le chemin de la poste à %s passe devant quelque chose à voir" % house)
		for footprint: Vector3 in footprints:
			var offset: Vector3 = (footprint - zone.global_position).abs()
			assert_true(offset.x < filmed.x and offset.z < filmed.z, "%s : la caméra filme tout le chemin" % house)


func test_the_bridge_keeps_the_postman_dry_and_the_river_lets_him_swim_across() -> void:
	var bridge: Node3D = (world.get_node("Scenery") as SquareScenery).bridge
	assert_almost_eq(bridge.global_position.x, VillagePlan.RIVER_X, 0.1, "le pont enjambe la rivière")
	for crossing: Dictionary in [{"z": 0.0, "wet": false}, {"z": 8.0, "wet": true}]:
		postman.controlled = false
		postman.global_position = Vector3(33.0, 0.0, crossing["z"])
		postman.walk_direction = Vector3.RIGHT
		var swam: bool = false
		for tick: int in 300:
			await wait_physics_frames(1)
			swam = swam or postman.swimming
		assert_eq(swam, crossing["wet"], "traversée en z = %s" % crossing["z"])
		assert_gt(postman.global_position.x, VillagePlan.RIVER_X + VillagePlan.RIVER_HALF_WIDTH, "il arrive sur l'autre rive")
