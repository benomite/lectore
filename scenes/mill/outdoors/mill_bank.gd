class_name MillBank
extends Node3D

const HOUSE: PackedScene = preload("res://assets/models/meshy/maison_pierre_rosier.glb")
const HOUSE_MODEL_FRONT: float = 0.36
const FARAWAY_HOUSES: Array[PackedScene] = [preload("res://assets/models/meshy/maison_colombages.glb"), preload("res://assets/models/meshy/maison_tourelle.glb"), preload("res://assets/models/meshy/boulangerie_mme_farine.glb")]
const CHURCH: PackedScene = preload("res://assets/models/meshy/eglise.glb")
const BENCH: PackedScene = preload("res://assets/models/meshy/mobilier/banc.glb")
const LETTER_BOX: PackedScene = preload("res://assets/models/meshy/mobilier/boite_aux_lettres.glb")
const PARAPET: float = 1.5
const LANDING_STONES: Array[int] = [5, 6]
const BIG_GATE_SCALE: float = 1.3
const SMALL_GATE_SCALE: float = 0.9
const HANDRAIL: float = 0.85
const DECK_WOOD: Color = Color(0.92, 0.76, 0.62)

var works: MillWorks
var story: MillStory
var ground: MillGround
var garden: MillGarden
var waters: MillWaters
var small_gate: Sluice
var big_gate: Sluice
var boat: RowingBoat
var swing: TreeSwing
var washing: WashingLine
var well: DrawWell
var smoke: ChimneySmoke
var lamp: LanternGlow
var for_sale: Node3D
var bottle: Node3D
var cabin: Cabin
var flock: BirdFlock

var _around_the_island: StaticBody3D


func _init(mill_works: MillWorks, mill_story: MillStory, ink: ShaderMaterial) -> void:
	works = mill_works
	story = mill_story
	waters = MillWaters.new(mill_works, ink)


func _ready() -> void:
	_lay_the_ground()
	add_child(waters)
	_stand_the_house()
	_build_the_race_and_the_wheel()
	_build_the_gates()
	_build_the_bridges_and_the_jetty()
	_ring_the_island_with_stones()
	_build_the_childrens_corners()
	_furnish_the_bank()
	_let_the_sparrows_come()
	_build_the_faraway_village()
	garden = MillGarden.new(ground)
	add_child(garden)


func _process(_delta: float) -> void:
	small_gate.fit_the_crank(works.crank_on == "small_gate")
	big_gate.fit_the_crank(works.crank_on == "big_gate")
	var is_peaceful: bool = story.has(&"last_word_given")
	smoke.visible = is_peaceful
	lamp.visible = is_peaceful
	for_sale.rotation.x = -1.45 if is_peaceful else 0.0


func let_nobody_climb_the_dry_island(walker: Vector3) -> void:
	var is_on_it: bool = MillPlan.distance_to_island(Vector2(walker.x, walker.z)) < 0.55
	_around_the_island.collision_layer = 0 if boat.is_afloat() or is_on_it else Solids.FURNITURE


func at(spot_name: String, above: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, MillPlan.facing(spot_name)), MillRelief.on_ground(MillPlan.spot(spot_name), above))


func _place(piece: Node3D, spot_name: String, above: float = 0.0) -> Node3D:
	piece.transform = at(spot_name, above)
	add_child(piece)
	return piece


func _lay_the_ground() -> void:
	ground = MillGround.new()
	var land: MeshInstance3D = MeshInstance3D.new()
	land.name = "Ground"
	land.mesh = MillRelief.sculpted().mesh
	land.material_override = ground.material()
	add_child(land)
	var inside: Rect2 = MillPlan.edges
	var fences: Array[CollisionShape3D] = []
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var fence: CollisionShape3D = Solids.box(Vector3(1.0 if side.x != 0.0 else 80.0, 30.0, 1.0 if side.y != 0.0 else 80.0))
		var middle: Vector2 = inside.get_center() + side * inside.size * 0.5
		fence.position = Vector3(middle.x, 0.0, middle.y)
		fences.append(fence)
	Solids.furniture(self, fences)


func _stand_the_house() -> void:
	var height: float = MillPlan.map["house"]["height"]
	var front: Vector2 = MillPlan.house_front()
	var house: Node3D = PaintedModel.standing(HOUSE, height)
	house.name = "House"
	house.position += Vector3(front.x, -0.04, front.y - 3.0)
	add_child(house)
	var plot: Rect2 = MillPlan.house_plot()
	Solids.walls(self, _walls_around_the_porch(plot.grow_individual(-0.15, -0.2, -0.15, -0.2), height * 0.85))
	smoke = ChimneySmoke.new()
	smoke.position = Vector3(front.x + 2.2, height, front.y - 2.8)
	add_child(smoke)
	lamp = LanternGlow.new()
	lamp.position = Vector3(front.x + 1.35, 1.75, front.y + 0.2)
	add_child(lamp)


static func _walls_around_the_porch(plot: Rect2, height: float) -> Array[CollisionShape3D]:
	var porch_from: float = FrontDoor.SILL.x - FrontDoor.PORCH_HALF_WIDTH
	var porch_to: float = FrontDoor.SILL.x + FrontDoor.PORCH_HALF_WIDTH
	var walls: Array[CollisionShape3D] = []
	for part: Rect2 in [Rect2(plot.position, Vector2(porch_from - plot.position.x, plot.size.y)), Rect2(porch_to, plot.position.y, plot.end.x - porch_to, plot.size.y),
			Rect2(porch_from, plot.position.y, porch_to - porch_from, FrontDoor.SILL.z - plot.position.y)]:
		var wall: CollisionShape3D = Solids.box(Vector3(part.size.x, height, part.size.y))
		wall.position += Vector3(part.get_center().x, 0.0, part.get_center().y)
		walls.append(wall)
	return walls


func _build_the_race_and_the_wheel() -> void:
	var middle: float = MillPlan.spot("wheel").x
	var stone: Joinery = Joinery.of(Joinery.STONE, Joinery.CREAM, 2.2)
	for side: float in [-1.0, 1.0]:
		stone.board(Vector3(0.36, 3.1, 4.0), Vector3(middle + side * 0.72, 0.42, -6.75))
	stone.board(Vector3(1.2, 1.6, 0.5), Vector3(middle, 0.1, -5.05))
	stone.board(Vector3(0.36, 1.5, 4.6), Vector3(middle + 1.32, -0.68, -2.6))
	stone.board(Vector3(0.36, 1.5, 4.6), Vector3(middle - 0.98, -0.68, -2.6))
	add_child(stone.built("Race"))
	var wheel: WaterWheel = WaterWheel.new(works)
	wheel.name = "WaterWheel"
	wheel.position = Vector3(middle, 0.0, MillPlan.spot("wheel").y)
	add_child(wheel)
	Solids.walls(self, [_filled(Vector3(middle + 0.17, 0.5, -2.7), Vector3(2.66, 3.0, 4.8)), _filled(Vector3(middle, 0.2, -6.75), Vector3(1.8, 2.5, 4.0)),
			_filled(Vector3(middle, 1.5, -8.575), Vector3(1.8, 5.0, 0.35)), _filled(Vector3(middle, 1.5, -5.6), Vector3(1.8, 5.0, 1.7)), _the_dead_end_behind_the_house()])


static func _the_dead_end_behind_the_house() -> CollisionShape3D:
	return _filled(Vector3(-0.1, 0.5, -5.5), Vector3(0.9, 6.0, 1.6))


static func _filled(middle: Vector3, size: Vector3) -> CollisionShape3D:
	var solid: CollisionShape3D = Solids.box(size)
	solid.position = middle
	return solid


func _build_the_gates() -> void:
	small_gate = Sluice.new(func() -> float: return works.small_gate, 1.2)
	big_gate = Sluice.new(func() -> float: return works.big_gate, 1.0)
	_stand_on_its_deck(small_gate, "small_gate")
	_stand_on_its_deck(big_gate, "big_gate")
	big_gate.scale = Vector3.ONE * BIG_GATE_SCALE
	small_gate.scale = Vector3.ONE * SMALL_GATE_SCALE
	var gate: Vector2 = MillPlan.spot("small_gate")
	var stone: Joinery = Joinery.of(Joinery.STONE, Joinery.CREAM, 2.2)
	for side: float in [-1.0, 1.0]:
		stone.board(Vector3(0.55, 2.7, 1.9), Vector3(gate.x + side * 0.95, 0.6, gate.y + 0.1))
	stone.board(Vector3(1.4, 1.2, 0.5), Vector3(gate.x, 1.35, gate.y - 0.1))
	stone.board(Vector3(1.4, 0.3, 1.6), Vector3(gate.x, -0.1, gate.y + 0.2))
	add_child(stone.built("SluiceHouse"))
	Solids.walls(self, [_filled(Vector3(gate.x, 0.2, gate.y + 0.1), Vector3(2.45, 2.5, 1.9))])
	add_child(Joinery.of(Joinery.PLASTER, Color(0.5, 0.44, 0.42)).board(Vector3(1.35, 0.75, 0.1), Vector3(gate.x, 0.42, gate.y + 0.18)).built("Culvert"))


func _stand_on_its_deck(sluice: Sluice, spot_name: String) -> void:
	var spot: Vector2 = MillPlan.spot(spot_name)
	sluice.position = Vector3(spot.x, MillRelief.walk_height_at(spot), spot.y)
	add_child(sluice)
	Solids.walls(sluice, [Solids.box(Vector3(sluice.width + 0.3, 1.4, 0.2))])


func _build_the_bridges_and_the_jetty() -> void:
	var bridge: Node3D = PaintedModel.standing(SquareScenery.BRIDGE_MODEL, SquareScenery.BRIDGE_HEIGHT)
	var stand: Node3D = Node3D.new()
	stand.name = "Bridge"
	stand.transform = MillPlan.bridge.stand(0.0)
	bridge.position.y -= SquareScenery.BRIDGE_DECK_SINK
	stand.add_child(bridge)
	add_child(stand)
	var stone: Joinery = Joinery.of(Joinery.STONE, Color(1.0, 0.84, 0.62), 2.2)
	for end: float in [-1.0, 1.0]:
		stone.board(Vector3(1.5, 1.7, 3.3), Vector3(end * 2.95, -0.95, 0.0))
	stand.add_child(stone.built("Abutments"))
	Solids.walls(stand, [_filled(Vector3(0.0, -0.2, PARAPET), Vector3(7.0, 2.4, 0.55)), _filled(Vector3(0.0, -0.2, -PARAPET), Vector3(7.0, 2.4, 0.55))])
	var wood: Joinery = Joinery.of(Joinery.WOOD, DECK_WOOD)
	for deck: Dictionary in MillPlan.map["footbridges"]:
		var half: Vector2 = Vector2(deck["half_size"][0], deck["half_size"][1])
		var planks: int = roundi(maxf(half.x, half.y) * 2.0 / 0.24)
		for i: int in planks:
			var along: float = (float(i) + 0.5) / planks * 2.0 - 1.0
			var is_wide: bool = half.x > half.y
			var size: Vector3 = Vector3(0.22, 0.07, half.y * 2.0) if is_wide else Vector3(half.x * 2.0, 0.07, 0.22)
			var spot: Vector2 = Vector2(deck["at"][0], deck["at"][1]) + (Vector2(along * half.x, 0.0) if is_wide else Vector2(0.0, along * half.y))
			wood.board(size, Vector3(spot.x, float(deck["top"]) - 0.035, spot.y), Vector3(0.0, sin(i * 7.0) * 0.02, 0.0))
		if deck.has("stands_on"):
			_carry(wood, deck)
	var jetty: Vector2 = MillPlan.spot("jetty")
	for post: Vector2 in [Vector2(-0.55, -2.2), Vector2(0.55, -2.2), Vector2(-0.55, -1.0), Vector2(0.55, -1.0)]:
		wood.pole(Vector3(jetty.x + post.x, -0.1, jetty.y + post.y), Vector3(jetty.x + post.x, 2.3 if post.y < -2.0 else 1.98, jetty.y + post.y), 0.07)
	add_child(wood.built("Decks"))
	var gauge: Vector2 = MillPlan.spot("gauge")
	var post: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(Vector3(gauge.x, -0.2, gauge.y - 1.5), Vector3(gauge.x, 2.5, gauge.y - 1.5), 0.08)
	add_child(post.built("Gauge"))
	add_child(Joinery.of(Joinery.PLASTER, Color(0.95, 0.35, 0.3)).pole(Vector3(gauge.x, MillWorks.REACHES_THE_WHEEL, gauge.y - 1.5), Vector3(gauge.x, MillWorks.POND_FULL, gauge.y - 1.5), 0.09).built("GaugeMark"))


func _carry(wood: Joinery, deck: Dictionary) -> void:
	var middle: Vector3 = Vector3(deck["at"][0], deck["top"], deck["at"][1])
	var half: Vector2 = Vector2(deck["half_size"][0], deck["half_size"][1])
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = middle + Vector3(0.0, 0.0, side * (half.y - 0.07))
		wood.board(Vector3(half.x * 2.0, 0.18, 0.14), edge + Vector3.DOWN * 0.15)
		wood.board(Vector3(half.x * 1.7, 0.09, 0.09), edge + Vector3.UP * HANDRAIL)
		for along: float in [-0.85, -0.3, 0.3, 0.85]:
			var foot: Vector3 = edge + Vector3(along * half.x, 0.0, 0.0)
			wood.pole(Vector3(foot.x, float(deck["stands_on"]), foot.z), foot + Vector3.UP * HANDRAIL, 0.07)
		Solids.furniture(self, [_filled(edge + Vector3.UP * 0.3, Vector3(half.x * 1.8, 2.6, 0.14))])


func _ring_the_island_with_stones() -> void:
	var island: Vector3 = MillPlan.island
	var walls: Array[CollisionShape3D] = []
	var landing: Array[CollisionShape3D] = []
	for i: int in 14:
		var out: Vector2 = Vector2.from_angle(TAU * i / 14)
		var spot: Vector2 = Vector2(island.x, island.y) + out * (island.z + 0.3)
		var is_a_landing: bool = i in LANDING_STONES
		for layer: int in 1 if is_a_landing else 3:
			var stone: MeshInstance3D = SteppingStones.boulder(i * 3 + layer)
			stone.position = Vector3(spot.x, 0.25 + layer * 0.55, spot.y) - Vector3(out.x, 0.0, out.y) * layer * 0.08
			stone.rotation.y = -out.angle() + layer
			stone.scale = Vector3(0.85, 1.0, 0.8)
			add_child(stone)
		var wall: CollisionShape3D = Solids.box(Vector3(0.3, 3.0, 1.3))
		wall.position = Vector3(spot.x + out.x * 0.35, 0.0, spot.y + out.y * 0.35)
		wall.rotation.y = -out.angle()
		(landing if is_a_landing else walls).append(wall)
	Solids.furniture(self, walls)
	_around_the_island = Solids.furniture(self, landing)


func _build_the_childrens_corners() -> void:
	cabin = Cabin.new()
	cabin.name = "Cabin"
	_place(cabin, "cabin", 0.1)
	boat = RowingBoat.new(works)
	boat.name = "Boat"
	_place(boat, "boat")
	swing = TreeSwing.new()
	swing.name = "Swing"
	_place(swing, "swing")
	bottle = Node3D.new()
	bottle.name = "Bottle"
	bottle.add_child(Joinery.of(Joinery.PLASTER, Color(0.5, 0.78, 0.62)).pole(Vector3.ZERO, Vector3(0.0, 0.22, 0.0), 0.075).pole(Vector3(0.0, 0.22, 0.0), Vector3(0.0, 0.36, 0.0), 0.07, 0.03).built("Glass"))
	bottle.add_child(Joinery.of(Joinery.PLASTER, Color(0.75, 0.62, 0.45)).pole(Vector3(0.0, 0.36, 0.0), Vector3(0.0, 0.95, 0.0), 0.01).built("String"))
	var tree: Vector2 = MillPlan.spot("apple_tree")
	var ribbon: RedRibbon = RedRibbon.new()
	ribbon.position.y = 0.95
	bottle.add_child(ribbon)
	bottle.position = MillRelief.on_ground(tree + Vector2(0.8, 0.75), 1.05)
	add_child(bottle)


func _furnish_the_bank() -> void:
	var bench: Node3D = _place(PaintedModel.of(BENCH, 0.85), "bench")
	Solids.furniture(bench, [Solids.box(Vector3(1.4, 1.0, 0.5))])
	var letter_box: Node3D = _place(PaintedModel.of(LETTER_BOX, 1.15), "mailbox")
	Solids.furniture(letter_box, [Solids.post(0.28)])
	washing = _place(WashingLine.new(), "washing_line") as WashingLine
	well = _place(DrawWell.new(story), "well") as DrawWell
	for_sale = _place(_board_on_two_posts("ForSale", Vector3(2.0, 0.85, 0.06), "À VENDRE\nMoulin avec étang", 0.17), "for_sale")
	_place(_board_on_two_posts("MailboxNames", Vector3(1.35, 0.62, 0.05), "Jeanne et Aubin\nLouise et Noé", 0.15, 0.75), "mailbox").position += Vector3(-1.2, 0.0, 0.0)
	_nail(cabin, CarvedBoard.saying("CABANE DE\nLOUISE ET NOÉ", Vector3(1.6, 0.5, 0.05), 0.16), Vector3(0.0, 1.9, 1.24))
	_nail(cabin, RedRibbon.new(), Vector3(0.72, 1.35, 1.04))
	for post: Dictionary in MillPlan.map["signposts"]:
		add_child(FingerPost.planted(post))


func _let_the_sparrows_come() -> void:
	flock = BirdFlock.new()
	flock.name = "Sparrows"
	var perches: Node3D = Node3D.new()
	perches.name = "Perches"
	flock.add_child(perches)
	for at_foot: Array in MillPlan.map["bird_perches"]:
		var perch: Marker3D = Marker3D.new()
		perch.position = MillRelief.on_ground(Vector2(at_foot[0], at_foot[1]))
		perches.add_child(perch)
	add_child(flock)


static func _nail(holder: Node3D, board: Node3D, where: Vector3) -> void:
	board.position = where
	holder.add_child(board)


static func _board_on_two_posts(board_name: String, size: Vector3, text: String, letters: float, height: float = 1.15) -> Node3D:
	var stand: Node3D = Node3D.new()
	stand.name = board_name
	var posts: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.4, 0.4]:
		posts.board(Vector3(0.09, height + size.y * 0.5, 0.07), Vector3(side * size.x, (height + size.y * 0.5) * 0.5, -0.06))
	stand.add_child(posts.built("Posts"))
	_nail(stand, CarvedBoard.saying(text, size, letters), Vector3(0.0, height, 0.0))
	Solids.walls(stand, [Solids.box(Vector3(size.x, height + size.y * 0.5, 0.2))])
	return stand


func _build_the_faraway_village() -> void:
	var centre: Vector2 = Vector2(MillPlan.map["far_village"]["at"][0], MillPlan.map["far_village"]["at"][1])
	var houses: Array[Array] = [[], [], []]
	var turns: Array[Array] = [[], [], []]
	for i: int in int(MillPlan.map["far_village"]["houses"]):
		var spot: Vector2 = centre + Vector2.from_angle(i * 2.4) * (4.0 + i * 1.5)
		houses[i % 3].append(MillRelief.on_ground(spot))
		turns[i % 3].append(i * 1.1)
	for kind: int in FARAWAY_HOUSES.size():
		add_child(PaintedGroup.built(FARAWAY_HOUSES[kind], 6.5, Array(houses[kind], TYPE_VECTOR3, &"", null), Array(turns[kind], TYPE_FLOAT, &"", null)))
	add_child(PaintedGroup.built(CHURCH, 14.0, [MillRelief.on_ground(centre)]))
