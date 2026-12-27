extends GutTest
## #161 : aller à chaque lieu fait partie du plaisir. Chaque chemin de la poste à une maison a de quoi
## regarder (rivière et pont vers la maison orange, carré de légumes vers la verte, boîte aux lettres
## vers la jaune), reste
## court (20 s au plus au pas normal du facteur) et mène bien à la porte. La caméra suit la marche
## (plans de zone bout à bout) et le village se charge d'un bloc : pas d'attente entre deux lieux.

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
const HOUSES: Array[String] = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
const MAX_WALK_SECONDS: float = 20.0
const ARRIVED: float = 0.4
const MAX_TRIP_TICKS: int = 1800

## Compte le temps de jeu vraiment écoulé : somme des `delta` physiques reçus (time_scale compris).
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


## Guide le facteur à vitesse normale (Engine.time_scale = 1, aucune accélération) jusqu'à `goal` ;
## rend le temps de jeu en secondes (ticks physiques / ticks par seconde), -1.0 s'il n'arrive pas.
func _walk_seconds(goal: Vector3) -> float:
	postman.controlled = false
	var start: float = clock.elapsed
	for tick: int in MAX_TRIP_TICKS:
		var to_goal: Vector3 = _flat(goal - postman.global_position)
		if to_goal.length() < ARRIVED:
			postman.walk_direction = Vector3.ZERO
			return clock.elapsed - start
		postman.walk_direction = to_goal.normalized()
		await wait_physics_frames(1)
	postman.walk_direction = Vector3.ZERO
	return -1.0


func test_each_path_has_something_to_see_between_the_post_office_and_the_door() -> void:
	var from_x: float = _door("PostOffice").x
	for house: String in HOUSES:
		var to_x: float = _door(house).x
		var things: Node = world.get_node("PathDecor/To" + house)
		var seen: int = 0
		for thing: Node in things.get_children():
			var spot: Node3D = thing as Node3D
			if spot is VisualInstance3D and spot.global_position.x > from_x and spot.global_position.x < to_x:
				seen += 1
		assert_gt(seen, 0, "le chemin de la poste à %s passe devant quelque chose à voir" % house)


func test_the_river_has_a_bridge_and_only_the_bridge_crosses_it() -> void:
	assert_not_null(world.get_node("PathDecor/ToHouseB/River"), "une rivière")
	var bridge: Node3D = world.get_node("PathDecor/ToHouseB/Bridge") as Node3D
	assert_not_null(bridge, "un pont")
	var bridge_z: float = bridge.global_position.z
	assert_almost_eq(bridge_z, _door("HouseB").z, 1.2, "le pont est sur la ligne de marche vers la maison orange")
	# Ailleurs que sur le pont, l'eau arrête le facteur : il passe par le pont.
	postman.controlled = false
	postman.global_position = Vector3(-3.0, 0.0, 5.0)
	postman.walk_direction = Vector3.RIGHT
	await wait_physics_frames(120)
	assert_lt(postman.global_position.x, 0.0, "la rivière barre le chemin hors du pont")


func test_every_delivery_door_is_reached_from_the_post_office_in_20_seconds_at_most() -> void:
	for house: String in HOUSES:
		var back: float = await _walk_seconds(_door("PostOffice"))
		assert_ne(back, -1.0, "retour à la poste avant d'aller à %s" % house)
		var seconds: float = await _walk_seconds(_door(house))
		assert_ne(seconds, -1.0, "la porte de %s est atteignable depuis la poste" % house)
		gut.p("trajet poste → %s : %.1f s à vitesse normale (%.1f m à %.1f m/s)" % [house, seconds, _flat(_door(house) - _door("PostOffice")).length(), postman.speed])
		var straight: float = _flat(_door(house) - _door("PostOffice")).length() / postman.speed
		assert_gte(seconds, straight * 0.9, "la durée mesurée concorde avec distance / vitesse (%.1f s)" % straight)
		assert_lte(seconds, MAX_WALK_SECONDS, "poste → %s : %.1f s" % [house, seconds])


func test_the_whole_village_is_one_scene_with_a_camera_zone_for_every_stretch_of_path() -> void:
	# Pas d'écran de chargement : poste, maisons, chemins et zones de caméra sont dans la même scène.
	assert_not_null(world.get_node("PostOffice"))
	assert_not_null(world.get_node("PathDecor"))
	# Les zones se touchent bout à bout le long du chemin : la caméra glisse sans trou.
	var zones: Array[CameraZone] = []
	for zone: Node in world.get_node("CameraZones").get_children():
		zones.append(zone as CameraZone)
	zones.sort_custom(func(a: CameraZone, b: CameraZone) -> bool: return a.global_position.x < b.global_position.x)
	for i: int in zones.size() - 1:
		var left: BoxShape3D = (zones[i].get_node("Shape") as CollisionShape3D).shape as BoxShape3D
		var right: BoxShape3D = (zones[i + 1].get_node("Shape") as CollisionShape3D).shape as BoxShape3D
		var gap: float = (zones[i + 1].global_position.x - right.size.x / 2.0) - (zones[i].global_position.x + left.size.x / 2.0)
		assert_lte(gap, 0.01, "pas de trou entre les zones %s et %s" % [zones[i].name, zones[i + 1].name])
