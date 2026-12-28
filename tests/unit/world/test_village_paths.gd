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
## Les rues à suivre de la poste à chaque porte (points de passage, avant la porte) : la place, puis la rue.
const ROUTES: Dictionary = {
	"HouseA": [Vector3(-6.0, 0.0, -5.5), Vector3(-9.0, 0.0, -2.0), Vector3(-16.0, 0.0, -2.0)],
	"HouseB": [Vector3(6.0, 0.0, -5.5), Vector3(9.0, 0.0, -2.0), Vector3(14.0, 0.0, -2.0)],
	"HouseC": [Vector3(-3.0, 0.0, -2.0), Vector3(-3.0, 0.0, 5.0), Vector3(-4.0, 0.0, 12.5), Vector3(-9.0, 0.0, 13.0)],
	"HouseD": [Vector3(6.0, 0.0, -5.5), Vector3(10.0, 0.0, -1.0), Vector3(30.0, 0.0, 0.5)],
	"HouseE": [Vector3(3.0, 0.0, -2.0), Vector3(3.0, 0.0, 5.0), Vector3(4.0, 0.0, 13.0), Vector3(10.0, 0.0, 13.0)],
	"HouseF": [Vector3(-6.0, 0.0, -5.5), Vector3(-9.0, 0.0, 0.0), Vector3(-26.0, 0.0, 1.0)],
}

class GameClock:
	extends Node
	var elapsed: float = 0.0

	func _physics_process(delta: float) -> void:
		elapsed += delta


var root: Control
var world: Node3D
var postman: Postman
var clock: GameClock


func before_each() -> void:
	Engine.time_scale = 1.0
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	clock = GameClock.new()
	world.add_child(clock)
	await wait_physics_frames(3)


func _door(building: String) -> Vector3:
	return (world.find_child(building, true, false) as Building).door().global_position


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _route_to(house: String) -> Array[Vector3]:
	var route: Array[Vector3] = []
	route.assign(ROUTES[house])
	route.append(_door(house))
	return route


func _route_length(route: Array[Vector3], from: Vector3) -> float:
	var length: float = 0.0
	var last: Vector3 = from
	for point: Vector3 in route:
		length += _flat(point - last).length()
		last = point
	return length


## Guide le facteur à vitesse normale (aucune accélération) par les points de passage ; rend le temps de jeu
## en secondes, -1.0 s'il n'arrive pas.
func _walk_seconds(route: Array[Vector3]) -> float:
	postman.controlled = false
	var start: float = clock.elapsed
	var step: int = 0
	for tick: int in MAX_TRIP_TICKS:
		var to_goal: Vector3 = _flat(route[step] - postman.global_position)
		var tolerance: float = ARRIVED if step == route.size() - 1 else ARRIVED * 3.0
		if to_goal.length() < tolerance:
			step += 1
			if step == route.size():
				postman.walk_direction = Vector3.ZERO
				return clock.elapsed - start
			continue
		postman.walk_direction = to_goal.normalized()
		await wait_physics_frames(1)
	postman.walk_direction = Vector3.ZERO
	return -1.0


func _distance_to_route(point: Vector3, route: Array[Vector3], from: Vector3) -> float:
	var best: float = INF
	var last: Vector3 = from
	for next: Vector3 in route:
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(_flat(point), _flat(last), _flat(next))
		best = minf(best, _flat(point).distance_to(closest))
		last = next
	return best


func test_each_path_has_something_to_see_along_the_way_to_the_door() -> void:
	var from: Vector3 = _door("PostOffice")
	for house: String in HOUSES:
		var route: Array[Vector3] = _route_to(house)
		var things: Node = world.get_node("PathDecor/To" + house)
		var seen: int = 0
		for thing: Node in things.get_children():
			var spot: Node3D = thing as Node3D
			if spot is VisualInstance3D and _distance_to_route(spot.global_position, route, from) < SEEN_FROM_THE_ROUTE:
				seen += 1
		assert_gt(seen, 0, "le chemin de la poste à %s passe devant quelque chose à voir" % house)


func test_the_river_has_a_bridge_and_only_the_bridge_crosses_it() -> void:
	assert_not_null(world.get_node("PathDecor/ToHouseB/River"), "une rivière")
	var bridge: Node3D = world.get_node("PathDecor/ToHouseB/Bridge") as Node3D
	assert_not_null(bridge, "un pont")
	var river: Node3D = world.get_node("PathDecor/ToHouseB/River") as Node3D
	assert_almost_eq(bridge.global_position.x, river.global_position.x, 0.1, "le pont enjambe la rivière")
	assert_almost_eq(bridge.global_position.z, 0.0, 0.5, "le pont est sur la rue de l'est")
	postman.controlled = false
	postman.global_position = Vector3(33.0, 0.0, 8.0)
	postman.walk_direction = Vector3.RIGHT
	await wait_physics_frames(120)
	assert_lt(postman.global_position.x, river.global_position.x, "la rivière barre le chemin hors du pont")
	postman.global_position = Vector3(33.0, 0.0, 0.0)
	await wait_physics_frames(2)
	await _walk_seconds([Vector3(41.0, 0.0, 0.0)] as Array[Vector3])
	assert_gt(postman.global_position.x, river.global_position.x, "le pont laisse passer")


func test_every_delivery_door_is_reached_from_the_post_office_by_the_streets_in_25_seconds_at_most() -> void:
	for house: String in HOUSES:
		postman.controlled = false
		postman.global_position = _door("PostOffice")
		await wait_physics_frames(2)
		var forward: Array[Vector3] = _route_to(house)
		var seconds: float = await _walk_seconds(forward)
		assert_ne(seconds, -1.0, "la porte de %s est atteignable depuis la poste" % house)
		var straight: float = _route_length(forward, _door("PostOffice")) / postman.speed
		gut.p("trajet poste → %s : %.1f s à vitesse normale (%.1f m à %.1f m/s)" % [house, seconds, _route_length(forward, _door("PostOffice")), postman.speed])
		assert_gte(seconds, straight * 0.9, "la durée mesurée concorde avec distance / vitesse (%.1f s)" % straight)
		assert_lte(seconds, MAX_WALK_SECONDS, "poste → %s : %.1f s" % [house, seconds])


func test_the_whole_village_is_one_scene_with_one_camera_zone_that_covers_every_path() -> void:
	assert_not_null(world.get_node("PostOffice"))
	assert_not_null(world.get_node("PathDecor"))
	var zone: CameraZone = world.get_node("CameraZones/VillageZone") as CameraZone
	var shape: BoxShape3D = (zone.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
	for house: String in HOUSES:
		for point: Vector3 in _route_to(house):
			var offset: Vector3 = point - zone.global_position
			assert_lt(absf(offset.x), shape.size.x * 0.5, "%s : la zone couvre le chemin" % house)
			assert_lt(absf(offset.z), shape.size.z * 0.5, "%s : la zone couvre le chemin" % house)
