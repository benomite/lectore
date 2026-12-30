class_name VillageCuriosities
extends Node3D

const HEN: PackedScene = preload("res://assets/models/meshy/animaux/poule.glb")
const SNAIL: PackedScene = preload("res://assets/models/meshy/animaux/escargot.glb")
const FROGS: PackedScene = preload("res://assets/models/meshy/animaux/grenouilles.glb")
const HEN_SPOTS: Array[Vector2] = [Vector2(-22.6, 16.6), Vector2(-21.4, 18.4), Vector2(-30.8, 19.0)]
const SNAIL_SPOTS: Array[Vector2] = [Vector2(7.0, 16.6), Vector2(-11.4, 16.0)]
const FROG_SPOTS: Array[Vector2] = [Vector2(3.4, 32.2), Vector2(36.0, 9.6)]
const HEN_HEIGHT: float = 0.75
const SNAIL_HEIGHT: float = 0.42
const FROGS_HEIGHT: float = 0.6
const LILY_PAD_SINK: float = 0.06

const TREES: Dictionary = {"Lindens": &"tree", "Poplars": &"tree", "Willows": &"tree", "AppleTrees": &"apple_tree"}
const FLOWERS: Array[String] = ["Hydrangeas", "FlowerPots"]
const LEAF_GREEN: Color = Color("#A7C47A")
const APPLE_RED: Color = Color("#D9584A")
const PETAL_BLUE: Color = Color("#9AA6DC")
const PETAL_VIOLET: Color = Color("#A58BD0")
const ARMFUL: float = 1.5
const LAVENDER_CROWN: float = 0.6
const CROWN_SHARE: float = 0.55
const SHAKE_ANGLE: float = 0.05
const SHAKE_SECONDS: float = 0.9
const SHAKES: float = 5.0
const SEAT_FORWARD: float = 0.24
const LAMP_SHARE: float = 0.82
const LAVENDER_CORNERS: Array[Vector2] = [Vector2(0.18, 0.5), Vector2(0.5, 0.12), Vector2(0.5, 0.5), Vector2(0.5, 0.88), Vector2(0.82, 0.5)]
const HOUSE_DOOR_FORWARD: float = 0.5
const DOOR_LAMP: Vector3 = Vector3(0.75, 1.9, -0.35)
const SECONDS_TO_THE_DOOR: float = 0.7
const SECONDS_LIT: float = 4.0
const JIGGLE_ANGLES: Array[float] = [0.07, -0.05, 0.03, 0.0]
const JIGGLE_SECONDS: float = 0.09

var all: Array[Curiosity] = []

var _square: Node3D


func build(square: Node3D, passer_by_lines: Array) -> void:
	_square = square
	var dressing: SquareDressing = square as SquareDressing
	_let_the_garden_answer(dressing.garden)
	_let_the_furniture_answer(square.get_node(^"Scenery") as SquareScenery)
	_let_the_doors_answer(square.get_node(^"Scenery") as SquareScenery)
	_let_the_decor_answer()
	if dressing.with_life:
		_let_village_life_answer(square.get_node(^"Life") as VillageLife)
		add(Curiosity.of(&"passer_by", 0.4).reacting(func(_postman: Postman) -> void: dressing.villager.stop_for_a_chat()).chatting(passer_by_lines), dressing.villager)
	_bring_the_animals()


func at_hand(ground: Vector3) -> Curiosity:
	var nearest: Curiosity = null
	for curiosity: Curiosity in all:
		if curiosity.is_at_hand(ground) and (nearest == null or _comes_before(curiosity, nearest, ground)):
			nearest = curiosity
	return nearest


func _comes_before(one: Curiosity, other: Curiosity, ground: Vector3) -> bool:
	if one.gives_way != other.gives_way:
		return other.gives_way
	return one.gap_to(ground) < other.gap_to(ground)


func of_kind(kind: StringName) -> Array[Curiosity]:
	return all.filter(func(curiosity: Curiosity) -> bool: return curiosity.kind == kind)


func add(curiosity: Curiosity, onto: Node3D, at: Vector3 = Vector3.ZERO) -> Curiosity:
	curiosity.position = at
	onto.add_child(curiosity)
	all.append(curiosity)
	return curiosity


func _let_the_garden_answer(garden: VillageGarden) -> void:
	for growth: PaintedGroup in garden.growths:
		var plant: String = String(growth.name)
		var size: float = float((VillageGarden.TREES.get(plant, {}) as Dictionary).get("trunk", 0.0))
		for i: int in growth.spots.size():
			if TREES.has(plant):
				var crown: float = float(VillageGarden.TREES[plant]["height"]) * CROWN_SHARE
				var falling: Color = APPLE_RED if plant == "AppleTrees" else LEAF_GREEN
				add(Curiosity.of(TREES[plant], size).heard(&"rustle").reacting(_shake.bind(growth, i, crown, falling)), self, growth.spots[i])
			elif plant in FLOWERS:
				add(Curiosity.of(&"flowers", size).low().reacting(_shake.bind(growth, i, 0.8, PETAL_BLUE)), self, growth.spots[i])
	for corner: Vector2 in LAVENDER_CORNERS:
		var spot: Vector2 = VillageGarden.LAVENDER_FIELD.position + VillageGarden.LAVENDER_FIELD.size * corner
		add(Curiosity.of(&"lavender", 0.6).low().reacting(_brush.bind(garden.lavender)), self, VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))


func _shake(_postman: Postman, growth: PaintedGroup, index: int, crown: float, falling: Color) -> void:
	var swing: Tween = create_tween()
	swing.tween_method(func(progress: float) -> void:
		growth.lean(index, sin(progress * SHAKES * TAU) * SHAKE_ANGLE * (1.0 - progress)), 0.0, 1.0, SHAKE_SECONDS)
	_shower(growth.spots[index] + Vector3.UP * crown, falling, false)


func _brush(postman: Postman, growth: PaintedGroup) -> void:
	for i: int in growth.spots.size():
		if growth.spots[i].distance_to(postman.global_position) < ARMFUL:
			_shake(postman, growth, i, LAVENDER_CROWN, PETAL_VIOLET)


func splash_at(spot: Vector3) -> void:
	_shower(spot, SplashDroplets.WATER_BLUE, true)


func _shower(from: Vector3, color: Color, jumps: bool) -> void:
	var shower: SplashDroplets = SplashDroplets.new()
	shower.color = color
	shower.jumps = jumps
	add_child(shower)
	shower.global_position = from
	shower.finished.connect(shower.queue_free)
	shower.splash()


func _let_the_furniture_answer(scenery: SquareScenery) -> void:
	for i: int in scenery.benches.spots.size():
		var bench: Transform3D = Transform3D(Basis(Vector3.UP, SquareScenery.BENCH_TURNS[i]), scenery.benches.spots[i])
		var seat: Transform3D = bench.translated_local(Vector3(0.0, 0.0, SEAT_FORWARD))
		add(Curiosity.of(&"bench", 0.5).reacting(func(postman: Postman) -> void: postman.sit_on(seat)), self, seat.origin)
	for spot: Vector3 in scenery.lanterns.spots:
		var lantern: Curiosity = add(Curiosity.of(&"lantern"), self, spot)
		lantern.reacting(_switch_lantern.bind(lantern))
	add(Curiosity.of(&"stall", 1.0).reacting(_jiggle.bind(scenery.stall)), scenery.stall)


func _switch_lantern(_postman: Postman, lantern: Curiosity) -> void:
	var glow: LanternGlow = lantern.get_node_or_null(^"Lantern") as LanternGlow
	if glow == null:
		glow = LanternGlow.new()
		glow.position.y = SquareScenery.LANTERN_HEIGHT * LAMP_SHARE
		glow.visible = false
		lantern.add_child(glow)
	glow.visible = not glow.visible


func _let_the_doors_answer(scenery: SquareScenery) -> void:
	for node: Node in _square.find_children("*", "Building", true, false):
		var door: Marker3D = (node as Building).door()
		_let_somebody_be_home(add(Curiosity.of(&"door").heard(&"knock"), door))
	for house: Node3D in scenery.street_houses:
		_let_somebody_be_home(add(Curiosity.of(&"door").heard(&"knock"), house, Vector3(0.0, 0.0, HOUSE_DOOR_FORWARD)))


func _let_somebody_be_home(door: Curiosity) -> void:
	var glow: LanternGlow = LanternGlow.new()
	glow.position = DOOR_LAMP
	glow.visible = false
	door.add_child(glow)
	door.reacting(func(_postman: Postman) -> void:
		var evening: Tween = glow.create_tween()
		evening.tween_interval(SECONDS_TO_THE_DOOR)
		evening.tween_callback(glow.show)
		evening.tween_interval(SECONDS_LIT)
		evening.tween_callback(glow.hide))


func _let_the_decor_answer() -> void:
	for node: Node in _square.find_children("*", "", true, false):
		if node is VegetableBed:
			add(Curiosity.of(&"vegetables", 0.9).low().heard(&"rustle").reacting(_rummage.bind(node)), node as Node3D)
		elif node is PaintedModel and String(node.name).contains("box"):
			add(Curiosity.of(&"mailbox", 0.2).reacting(_jiggle.bind(node)), node as Node3D)
		elif node is PaintedModel and String(node.name).contains("Parcel"):
			add(Curiosity.of(&"parcel", 0.2).low().reacting(_jiggle.bind(node)), node as Node3D)


func _let_village_life_answer(life: VillageLife) -> void:
	add(Curiosity.of(&"fountain", SquareScenery.FOUNTAIN_RADIUS).heard(&"splash").reacting(func(_postman: Postman) -> void: life.splash.splash()), self, SquareScenery.FOUNTAIN_POSITION)
	add(Curiosity.of(&"bell_post", 0.2).heard(&"bell_post").reacting(func(_postman: Postman) -> void: life.bell_post.ring()), life.bell_post)
	add(Curiosity.of(&"washing_line", 0.8).reacting(func(_postman: Postman) -> void: life.washing_line.flap()), life.washing_line)
	for duck: Critter in life.ducks.ducks:
		add(Curiosity.of(&"duck", 0.8).heard(&"quack").low().reacting(func(_postman: Postman) -> void: duck.hop()), duck)


func _bring_the_animals() -> void:
	for spot: Vector2 in HEN_SPOTS:
		_bring(&"hen", Critter.winged(HEN, HEN_HEIGHT, BirdWings.HEN, 1.6, 0.5), VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)), &"cluck", &"hop")
	for spot: Vector2 in SNAIL_SPOTS:
		_bring(&"snail", Critter.of(SNAIL, SNAIL_HEIGHT, 0.7, 0.05), VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)), &"", &"tuck_in")
	for spot: Vector2 in FROG_SPOTS:
		_bring(&"frogs", Critter.of(FROGS, FROGS_HEIGHT), Vector3(spot.x, VillageRelief.water_level_at(spot) - LILY_PAD_SINK, spot.y), &"croak", &"hop")


func _bring(kind: StringName, critter: Critter, at: Vector3, voice: StringName, gesture: StringName) -> void:
	critter.name = "%s%d" % [String(kind).capitalize(), of_kind(kind).size()]
	critter.position = at
	add_child(critter)
	add(Curiosity.of(kind, 0.2).heard(voice).low().reacting(func(postman: Postman) -> void:
		if critter.roaming > 0.0:
			critter.look_at_spot(postman.global_position)
		critter.call(gesture)), critter)


func _rummage(postman: Postman, bed: VegetableBed) -> void:
	for vegetable: MeshInstance3D in bed.vegetables:
		_jiggle(postman, vegetable)


func _jiggle(_postman: Postman, thing: Node3D) -> void:
	var bounce: Tween = create_tween()
	var upright: float = thing.rotation.z
	for angle: float in JIGGLE_ANGLES:
		bounce.tween_property(thing, "rotation:z", upright + angle, JIGGLE_SECONDS).set_trans(Tween.TRANS_SINE)
