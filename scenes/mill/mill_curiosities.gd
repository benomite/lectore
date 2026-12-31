class_name MillCuriosities
extends Node3D

const FROGS: PackedScene = preload("res://assets/models/meshy/animaux/grenouilles.glb")
const HEN: PackedScene = preload("res://assets/models/meshy/animaux/poule.glb")
const SNAIL: PackedScene = preload("res://assets/models/meshy/animaux/escargot.glb")
const TREE_SOUNDS: Dictionary = {"Willows": Stirring.LEAF_GREEN, "Lindens": Stirring.LEAF_GREEN, "Poplars": Stirring.LEAF_GREEN, "AppleTrees": Stirring.APPLE_RED}
const HENS_AT: Array[Vector2] = [Vector2(-7.5, 1.8), Vector2(-3.4, 4.6)]
const SNAIL_AT: Vector2 = Vector2(4.6, 1.4)
const STEP_UP: float = 1.0
const CROWN: float = 2.4

var all: Array[Curiosity] = []

var _animals: Dictionary = {}

var _scene: MillScene
var _works: MillWorks
var _story: MillStory


func build(scene: MillScene) -> void:
	_scene = scene
	_works = scene.works
	_story = scene.story
	_on_the_bank(scene.bank)
	_in_the_garden(scene.bank.garden)
	_in_the_kitchen(scene.indoors.kitchen)
	_in_the_loft(scene.indoors.loft)
	_keep_each_floor_to_itself()
	_bring_the_animals()


func _keep_each_floor_to_itself() -> void:
	for thing: Curiosity in all:
		if MillIndoors.is_indoors(Vector2(thing.global_position.x, thing.global_position.z)):
			thing.reach_up = MillStairs.RISE * 0.6


func at_hand(ground: Vector3) -> Curiosity:
	return Curiosity.nearest(all, ground)


func of_kind(kind: StringName) -> Curiosity:
	return all.filter(func(curiosity: Curiosity) -> bool: return curiosity.kind == kind).front()


func _process(_delta: float) -> void:
	of_kind(&"word_4").is_open = _works.is_meadow_dry()
	of_kind(&"crank").is_open = not _story.has(&"crank")
	of_kind(&"field_gate").is_open = not _scene.bank.enclosure.gates[0].is_open()
	of_kind(&"swing").is_open = _scene.bank.swing.rider == null


func _add(kind: StringName, onto: Node3D, at: Vector3 = Vector3.ZERO, size: float = 0.0) -> Curiosity:
	var curiosity: Curiosity = Curiosity.of(kind, size)
	curiosity.position = at
	onto.add_child(curiosity)
	all.append(curiosity)
	return curiosity


func _written(text_id: String, onto: Node3D, at: Vector3 = Vector3.ZERO, size: float = 0.0) -> Curiosity:
	return _add(StringName(text_id), onto, at, size).reacting(func(_by: Postman) -> void: _scene.read(text_id))


func _on_the_bank(bank: MillBank) -> void:
	_written("for_sale", bank.for_sale)
	_written("mailbox", self, bank.at("mailbox").origin + Vector3(-0.6, 0.0, 0.0), 0.3)
	_add(&"small_gate", bank.small_gate).reacting(_handle_a_gate.bind("small_gate"))
	_add(&"big_gate", bank.big_gate).reacting(_handle_a_gate.bind("big_gate"))
	_keep_the_gates_out_of_reach_from_below(bank)
	_in_the_willow(bank)
	_around_the_bench(bank)
	_written("cabin", bank.cabin, Vector3(-0.9, 0.0, 1.5))
	_written("word_4", bank.cabin, Vector3(0.35, 0.0, -0.4)).low()
	_written("word_5", self, Vector3(bank.bottle.position.x, 0.0, bank.bottle.position.z), -0.2)
	_written("apple_tree", self, bank.at("apple_tree").origin + Vector3(0.7, 0.0, -0.5), -0.2)
	_add(&"field_gate", bank.enclosure.gates[0], Vector3(1.9, 0.0, 0.0), 0.5).heard(&"knock").reacting(func(_by: Postman) -> void: bank.enclosure.gates[0].rattle())
	_add(&"boat", bank.boat, Vector3.ZERO, 1.6).reacting(_scene.board_the_boat).after_the_others()
	_add(&"swing", bank.swing, Vector3.ZERO).reacting(_scene.ride_the_swing)
	_add(&"washing_line", bank.washing, Vector3.ZERO, 0.6).heard(&"rustle").reacting(func(_by: Postman) -> void: bank.washing.flap())
	_add(&"well", bank.well, Vector3.ZERO, 0.6).reacting(_draw_water.bind(bank.well))
	_add(&"door", self, FrontDoor.SILL).reacting(func(_by: Postman) -> void: _scene.go_in())
	_add(&"wheel", self, MillRelief.on_ground(MillPlan.spot("wheel")) + Vector3(1.5, 0.0, 0.0), 0.4).after_the_others().heard(&"knock")
	_add(&"louise", _scene.louise, Vector3.ZERO, 0.5).reacting(func(_by: Postman) -> void: _scene.talk_to_louise())


func _in_the_willow(bank: MillBank) -> void:
	var foot: Transform3D = bank.at("willow")
	var hollow: Node3D = Node3D.new()
	hollow.name = "Hollow"
	hollow.transform = foot
	add_child(hollow)
	hollow.add_child(Joinery.of(Joinery.PLASTER, Color(0.5, 0.4, 0.36)).pole(Vector3(0.0, 0.35, 0.36), Vector3(0.0, 0.95, 0.34), 0.2, 0.14).built("Dark"))
	var paper: Node3D = WrittenPaper.of(Vector2(0.24, 0.3), Palette.TERRACOTTA)
	paper.position = Vector3(-0.04, 0.6, 0.57)
	paper.rotation.x = 1.25
	hollow.add_child(paper)
	var ribbon: RedRibbon = RedRibbon.new()
	ribbon.position = Vector3(-0.1, 1.3, 0.4)
	ribbon.scale = Vector3.ONE * 1.5
	hollow.add_child(ribbon)
	var crank: Node3D = Sluice.crank()
	crank.position = Vector3(0.45, 0.12, 0.65)
	crank.rotation = Vector3(-1.2, 0.5, 0.0)
	hollow.add_child(crank)
	_written("word_2", hollow, Vector3(-0.3, 0.0, 0.6))
	_add(&"crank", hollow, Vector3(0.6, 0.0, 0.8)).low().heard(&"pickup").reacting(func(_by: Postman) -> void: _scene.pick_up(&"crank"))
	crank.visible = not _story.has(&"crank")
	_scene.kept.connect(func() -> void: crank.visible = not _story.has(&"crank"))


func _around_the_bench(bank: MillBank) -> void:
	var bench: Transform3D = bank.at("bench")
	var seat: Transform3D = bench.translated_local(Vector3(0.0, 0.0, 0.24))
	var paper: Node3D = WrittenPaper.of(Vector2(0.28, 0.34), Palette.TERRACOTTA)
	paper.transform = bench.translated_local(Vector3(0.75, 0.06, 0.15))
	add_child(paper)
	var ribbon: RedRibbon = RedRibbon.new()
	ribbon.transform = bench.translated_local(Vector3(0.75, 0.6, -0.3)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	add_child(ribbon)
	_written("word_3", self, bench.translated_local(Vector3(0.95, 0.0, 0.3)).origin, -0.35).low()
	_add(&"seat", self, seat.origin, -0.2).reacting(func(by: Postman) -> void: by.sit_on(seat))


func _keep_the_gates_out_of_reach_from_below(bank: MillBank) -> void:
	for gate: Sluice in [bank.small_gate, bank.big_gate]:
		(gate.find_child("Curiosity_*", false, false) as Curiosity).reach_up = STEP_UP


func _handle_a_gate(_by: Postman, gate: String) -> void:
	if _works.crank_on != gate:
		_scene.look_in_the_bag_for(&"crank")
	elif is_equal_approx(_works.get(gate), 1.0 if _works.get(gate + "_open") else 0.0):
		_works.crank_on = ""
		_scene.pick_up(&"crank")


func use(thing: StringName, on: Curiosity) -> bool:
	if thing == &"crank" and on.kind in [&"small_gate", &"big_gate"]:
		_turn_a_gate(String(on.kind))
		return true
	if thing == &"cog" and on.kind == &"gear":
		_mend_the_gear()
		return true
	return false


func _turn_a_gate(gate: String) -> void:
	_works.crank_on = gate
	_works.set(gate + "_open", not _works.get(gate + "_open"))
	_scene.sound(&"crank")
	_scene.keep()


func _draw_water(_by: Postman, well: DrawWell) -> void:
	if well.has_the_cog_at_hand():
		_scene.sound(&"pickup")
		_scene.pick_up(&"cog")
		return
	well.is_drawn = not well.is_drawn
	_scene.sound(&"crank" if well.is_drawn else &"splash")


func _mend_the_gear() -> void:
	_works.gear_is_whole = true
	_scene.sound(&"knock")
	_scene.keep()


func _in_the_garden(garden: MillGarden) -> void:
	for kind: String in TREE_SOUNDS:
		var growth: PaintedGroup = garden.trees[kind]
		for i: int in growth.spots.size():
			_add(&"tree", self, growth.spots[i], 0.3).after_the_others().heard(&"rustle").reacting(func(_by: Postman) -> void: shake_the_tree(kind, i))
	for kind: String in ["Hydrangeas", "Lavender"]:
		var flowers: PaintedGroup = garden.trees[kind]
		for i: int in flowers.spots.size():
			_add(&"flowers", self, flowers.spots[i], -0.4).after_the_others().low().heard(&"rustle").reacting(func(_by: Postman) -> void: Stirring.shake(flowers, i, 0.6, Stirring.PETAL_VIOLET))


func shake_the_tree(kind: String, index: int) -> void:
	var growth: PaintedGroup = _scene.bank.garden.trees[kind]
	if TREE_SOUNDS[kind] == Stirring.APPLE_RED:
		_scene.loose.drop_apples_from(growth.spots[index])
	Stirring.shake(growth, index, CROWN, Stirring.LEAF_GREEN)


func ring_the_mill_bell() -> void:
	_scene.indoors.loft.ring()
	_scene.sound(&"mill_bell")
	_story.louise_notices("bell")


func critters(kind: StringName) -> Array:
	return _animals.get(kind, [])


func _in_the_kitchen(kitchen: MillKitchen) -> void:
	_written("word_1", kitchen, MillKitchen.MANTEL + Vector3(0.45, 0.0, 0.2))
	_written("notebook", kitchen, MillKitchen.TABLE + Vector3(-0.5, 0.0, 0.3), -0.3)
	_written("heights", kitchen, MillKitchen.PANTRY + Vector3(0.0, 0.0, -0.4), -0.2)
	_written("hunt_list", kitchen, MillKitchen.HUNT_LIST, -0.2)
	_written("basket_words", kitchen, kitchen.against(&"east", MillKitchen.NOTES_AT + 0.2, 0.0, 0.3), -0.1)
	_add(&"kitchen_basket", kitchen, kitchen.against(&"east", MillKitchen.LIFT_AT, 0.0, BasketLift.DEPTH), 0.1).reacting(_reach_into.bind(kitchen.lift))
	_add(&"front_door", kitchen, MillKitchen.DOOR_AT).reacting(func(_by: Postman) -> void: _scene.go_out())
	_add(&"pot", kitchen, MillKitchen.MANTEL + Vector3(-0.5, 0.0, 0.2)).heard(&"bell_post").reacting(func(_by: Postman) -> void: Stirring.jiggle(kitchen.pot))
	for chair: Node3D in kitchen.chairs:
		_add(&"chair", chair, Vector3(0.0, 0.0, -0.35), -0.7).reacting(func(by: Postman) -> void: by.sit_on(chair.global_transform.translated_local(Vector3(0.0, 0.0, 0.05))))


func _in_the_loft(loft: MillLoft) -> void:
	_written("word_6", loft, MillLoft.BELL_STOOL + Vector3(0.3, 0.0, 0.2), 0.2)
	_written("loft_notebook", loft, MillLoft.DESK, 0.1)
	_add(&"bell", loft, MillLoft.BELL_ROPE + Vector3(0.3, 0.0, 0.0)).reacting(func(_by: Postman) -> void: ring_the_mill_bell())
	_written("brake", loft, loft.against(&"east", MillLoft.BRAKE_PAPER_AT, 0.0, 0.3), -0.2)
	_add(&"brake_lever", loft, MillLoft.BRAKE + Vector3(0.3, 0.0, -0.1)).reacting(func(_by: Postman) -> void:
		_works.brake_on = not _works.brake_on
		_scene.sound(&"crank")
		_scene.keep())
	_add(&"gear", loft, MillLoft.GEAR * Vector3(1.0, 0.0, 1.0) + Vector3(-0.4, 0.0, 0.0)).reacting(func(_by: Postman) -> void: _scene.look_in_the_bag_for(&"cog"))
	_add(&"loft_basket", loft, loft.against(&"east", MillLoft.LIFT_AT, 0.0, BasketLift.DEPTH), 0.1).reacting(_reach_into.bind(loft.lift))
	_add(&"millstones", loft, MillLoft.MILLSTONES, 0.5).after_the_others().heard(&"knock")


func _reach_into(_by: Postman, lift: BasketLift) -> void:
	if lift.is_here() and not _story.has(&"last_word"):
		_story.note(&"last_word")
		_works.basket_is_laden = false
		_scene.read("last_word")
	else:
		_scene.read("basket")


func _bring_the_animals() -> void:
	for spot: Vector2 in HENS_AT:
		_bring(&"hen", Critter.winged(HEN, 0.62, BirdWings.HEN, 1.4, 0.45), MillRelief.on_ground(spot), &"cluck", &"hop")
	_bring(&"snail", Critter.of(SNAIL, 0.3, 0.6, 0.04), MillRelief.on_ground(SNAIL_AT), &"", &"tuck_in")
	var stream: Vector2 = MillPlan.spot("bridge_frogs")
	_bring(&"frogs", Critter.of(FROGS, 0.42), Vector3(stream.x, MillRelief.RIVER_LEVEL - 0.05, stream.y), &"croak", &"hop")


func _bring(kind: StringName, critter: Critter, at: Vector3, voice: StringName, gesture: StringName) -> void:
	critter.name = "%s%d" % [String(kind).capitalize(), all.size()]
	critter.on_walkway = MillRelief.on_walkway
	critter.position = at
	add_child(critter)
	_animals.get_or_add(kind, []).append(critter)
	_add(kind, critter, Vector3.ZERO, 0.2).after_the_others().heard(voice).low().reacting(func(_by: Postman) -> void: critter.call(gesture))
