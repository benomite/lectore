class_name MillKitchen
extends MillRoom

const WALL_HEIGHT: float = MillStairs.RISE - 0.1
const DOOR_SILL: Vector3 = Vector3(-1.4, 0.0, 2.75)
const DOOR_AT: Vector3 = Vector3(-1.4, 0.0, 2.3)
const MANTEL: Vector3 = Vector3(-2.4, 0.0, -1.7)
const TABLE: Vector3 = Vector3(0.7, 0.0, 0.35)
const PANTRY: Vector3 = Vector3(-3.1, 0.0, -0.45)
const HUNT_LIST: Vector3 = Vector3(-3.1, 0.0, 0.95)
const FIREWOOD: Vector3 = Vector3(2.8, 0.0, -2.15)
const LIFT_AT: float = 1.8
const NOTES_AT: float = 0.45

var works: MillWorks
var story: MillStory
var lift: BasketLift
var pot: Node3D
var cat_place: Vector3 = Vector3(-2.4, 0.0, -1.05)
var chairs: Array[Node3D] = []

var _fire: Node3D


func _init(mill_works: MillWorks, mill_story: MillStory) -> void:
	super()
	works = mill_works
	story = mill_story


func _ready() -> void:
	raise(WALL_HEIGHT, Joinery.PLASTER, Color(0.98, 1.16, 1.3))
	_build_the_hearth()
	add_child(MillStairs.climbing())
	block(Vector3(MillStairs.TOP - MillStairs.RAIL_FROM, WALL_HEIGHT, 0.1), Vector3((MillStairs.TOP + MillStairs.RAIL_FROM) * 0.5, 0.0, MillStairs.EDGE))
	_stack_the_firewood()
	shut_out_the_sky()
	_build_the_pantry_door()
	_frame_the_front_door()
	_lay_the_table()
	_fill_the_dresser()
	lift = BasketLift.new(works, story, false)
	hang(lift, &"east", LIFT_AT, 0.0, 0.0)
	block(Vector3(0.9, 3.0, 1.0), against(&"east", LIFT_AT, 0.0, 0.4))
	pin_a_paper(&"east", NOTES_AT, 1.35, Vector2(0.3, 0.4), Palette.RIVER_BLUE)
	pin_a_paper(&"east", NOTES_AT + 0.3, 1.2, Vector2(0.22, 0.3), Palette.LINDEN)
	pin_a_paper(&"west", HUNT_LIST.z, 1.1, Vector2(0.42, 0.55), Palette.RIVER_BLUE)
	open_a_window(&"west", 1.95, 1.65, Vector2(0.9, 1.0))
	open_a_window(&"south", 1.5, 1.65, Vector2(1.2, 1.1))
	_edge_the_walls()
	light_from(Vector3(0.6, 2.2, 0.8), 1.3, 7.0)


func _process(delta: float) -> void:
	super(delta)
	_fire.visible = story.has(&"last_word_given")


func _edge_the_walls() -> void:
	for side: StringName in SIDES:
		var wide: float = SIZE.x if (SIDES[side] as Vector2).x == 0.0 else SIZE.y
		hang(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).board(Vector3(wide, 0.2, 0.12), Vector3.ZERO).board(Vector3(wide, 0.14, 0.04), Vector3(0.0, 0.17 - WALL_HEIGHT, 0.0)).built("Edge"), side, 0.0, WALL_HEIGHT - 0.1, 0.03)


func _stack_the_firewood() -> void:
	var logs: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 7
	for row: int in 6:
		for log_at: int in 6 - row % 2:
			var middle: Vector3 = Vector3(-0.5 + (log_at + row % 2 * 0.5) * 0.2, 0.1 + row * 0.17, chance.randf_range(-0.04, 0.04))
			logs.pole(middle - Vector3(0.0, 0.0, 0.5), middle + Vector3(0.0, 0.0, 0.5), chance.randf_range(0.085, 0.1))
	stand(logs.built("Firewood"), FIREWOOD)
	block(Vector3(1.3, 1.1, 1.2), FIREWOOD)


func _build_the_hearth() -> void:
	var stone: Joinery = Joinery.of(Joinery.STONE, Joinery.CREAM, 1.6)
	for side: float in [-0.85, 0.85]:
		stone.board(Vector3(0.36, 1.35, 0.75), Vector3(side, 0.675, 0.37))
	stone.board(Vector3(2.06, 0.1, 1.0), Vector3(0.0, 0.05, 0.5))
	stone.board(Vector3(1.7, 1.5, 0.45), Vector3(0.0, 2.2, 0.22))
	hang(stone.built("Hearth"), &"north", MANTEL.x, 0.0, 0.0)
	hang(Joinery.of(Joinery.PLASTER, Color(0.35, 0.28, 0.27)).board(Vector3(1.36, 1.35, 0.04), Vector3(0.0, 0.7, 0.03)).built("Soot"), &"north", MANTEL.x, 0.0, 0.0)
	hang(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).board(Vector3(2.3, 0.14, 0.9), Vector3(0.0, 1.42, 0.45)).built("Mantel"), &"north", MANTEL.x, 0.0, 0.0)
	pot = Node3D.new()
	pot.name = "Pot"
	pot.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).pole(Vector3(0.0, -0.78, 0.0), Vector3(0.0, -0.5, 0.0), 0.18, 0.25).pole(Vector3(0.0, -0.5, 0.0), Vector3(0.0, 0.0, 0.0), 0.012).built("Iron"))
	hang(pot, &"north", MANTEL.x, 1.35, 0.42)
	var word: Node3D = pin_a_paper(&"north", MANTEL.x + 0.35, 1.66, Vector2(0.26, 0.34), Palette.TERRACOTTA)
	word.position.z += 0.5
	word.rotate_object_local(Vector3.RIGHT, -0.25)
	var ribbon: Node3D = hang(RedRibbon.new(), &"north", MANTEL.x + 0.35, 1.42, 0.95)
	ribbon.scale = Vector3.ONE * 0.8
	var jars: Joinery = Joinery.of(Joinery.PLASTER, Color(0.62, 0.8, 0.95))
	for i: int in 3:
		jars.pole(Vector3(-0.8 + i * 0.27, 1.49, 0.5), Vector3(-0.8 + i * 0.27, 1.74 - i * 0.04, 0.5), 0.1, 0.07)
	hang(jars.built("Jars"), &"north", MANTEL.x, 0.0, 0.0)
	hang(_bowls([Vector3(0.85, 1.49, 0.5)]).built("FifthBowl"), &"north", MANTEL.x, 0.0, 0.0)
	_fire = Node3D.new()
	var flames: MeshInstance3D = MeshInstance3D.new()
	var flame: CylinderMesh = CylinderMesh.new()
	flame.top_radius = 0.0
	flame.bottom_radius = 0.16
	flame.height = 0.4
	flame.material = FlatPaint.of(Color("#F2A24A"))
	flames.mesh = flame
	flames.position = Vector3(0.0, 0.3, 0.42)
	_fire.add_child(flames)
	var glow: LanternGlow = LanternGlow.new()
	glow.position = Vector3(0.0, 0.3, 0.45)
	_fire.add_child(glow)
	hang(_fire, &"north", MANTEL.x, 0.0, 0.0)
	block(Vector3(2.1, 2.0, 0.9), against(&"north", MANTEL.x, 0.0, 0.4))


func _build_the_pantry_door() -> void:
	var door: Joinery = Joinery.of(Joinery.WOOD, Color(0.72, 0.86, 0.92))
	for i: int in 5:
		door.board(Vector3(0.17, 1.95, 0.05), Vector3(-0.36 + i * 0.18, 0.98, 0.03))
	hang(door.built("PantryDoor"), &"west", PANTRY.z, 0.0, 0.0)
	var frame: Joinery = Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD)
	for side: float in [-0.54, 0.54]:
		frame.board(Vector3(0.18, 2.05, 0.12), Vector3(side, 1.02, 0.05))
	frame.board(Vector3(1.26, 0.16, 0.12), Vector3(0.0, 2.1, 0.05))
	hang(frame.built("PantryFrame"), &"west", PANTRY.z, 0.0, 0.0)
	var marks: Joinery = Joinery.of(Joinery.PLASTER, Joinery.DARK_OAK)
	for height: float in [0.98, 1.07, 1.14, 1.24, 1.33, 1.72]:
		marks.board(Vector3(0.13, 0.014, 0.02), Vector3(-0.54, height, 0.115))
	hang(marks.built("Heights"), &"west", PANTRY.z, 0.0, 0.0)


func _frame_the_front_door() -> void:
	var frame: Joinery = Joinery.of(Joinery.STONE, Joinery.CREAM, 1.6)
	var opening: Vector2 = FrontDoor.OPENING
	for side: float in [-1.0, 1.0]:
		frame.board(Vector3(0.18, opening.y + 0.16, 0.14), Vector3(side * (opening.x * 0.5 + 0.09), opening.y * 0.5 + 0.08, 0.05))
	frame.board(Vector3(opening.x + 0.5, 0.2, 0.16), Vector3(0.0, opening.y + 0.1, 0.06))
	hang(frame.built("DoorFrame"), &"south", DOOR_AT.x, 0.0, 0.0)


func _lay_the_table() -> void:
	var table: Node3D = Node3D.new()
	table.name = "Table"
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	wood.board(Vector3(1.9, 0.07, 1.0), Vector3(0.0, 0.78, 0.0))
	for x: float in [-0.82, 0.82]:
		for z: float in [-0.38, 0.38]:
			wood.board(Vector3(0.09, 0.76, 0.09), Vector3(x, 0.38, z))
	table.add_child(wood.built("Boards"))
	var notebook: Node3D = WrittenPaper.notebook(Color(0.55, 0.38, 0.3))
	notebook.position = Vector3(-0.45, 0.82, 0.12)
	notebook.rotation.y = 0.2
	table.add_child(notebook)
	table.add_child(_bowls([Vector3(0.35, 0.815, -0.25), Vector3(0.7, 0.815, 0.2), Vector3(0.15, 0.815, 0.25), Vector3(-0.1, 0.815, -0.28)]).built("Bowls"))
	stand(table, TABLE)
	block(Vector3(1.9, 1.0, 1.0), TABLE)
	for place: Vector3 in [Vector3(-0.4, -0.85, 0.0), Vector3(0.5, -0.85, 0.0), Vector3(-0.4, 0.88, PI), Vector3(0.5, 0.9, PI)]:
		var chair: Node3D = _chair()
		chairs.append(stand(chair, TABLE + Vector3(place.x, 0.0, place.y), place.z + 0.08 * chairs.size()))
		Solids.furniture(chair, [Solids.box(Vector3(0.42, 0.95, 0.42))])


static func _bowls(spots: Array[Vector3]) -> Joinery:
	var bowls: Joinery = Joinery.of(Joinery.PLASTER, Color(1.05, 0.72, 0.6))
	for spot: Vector3 in spots:
		bowls.pole(spot, spot + Vector3.UP * 0.085, 0.06, 0.11)
	return bowls


static func _chair() -> Node3D:
	var chair: Node3D = Node3D.new()
	chair.name = "Chair"
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD)
	wood.board(Vector3(0.42, 0.05, 0.4), Vector3(0.0, 0.46, 0.0))
	for x: float in [-0.18, 0.18]:
		wood.beam(Vector3(x, 0.0, 0.17), Vector3(x, 0.45, 0.17), 0.045)
		wood.beam(Vector3(x, 0.0, -0.18), Vector3(x, 0.98, -0.2), 0.045)
	for height: float in [0.68, 0.88]:
		wood.board(Vector3(0.38, 0.07, 0.03), Vector3(0.0, height, -0.195))
	chair.add_child(wood.built("Wood"))
	return chair


func _fill_the_dresser() -> void:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	wood.board(Vector3(1.3, 0.85, 0.45), Vector3(0.0, 0.43, 0.23))
	for height: float in [1.2, 1.6, 2.0]:
		wood.board(Vector3(1.3, 0.05, 0.26), Vector3(0.0, height, 0.14))
	for side: float in [-0.63, 0.63]:
		wood.board(Vector3(0.05, 1.25, 0.28), Vector3(side, 1.42, 0.14))
	hang(wood.built("Dresser"), &"east", -0.75, 0.0, 0.0)
	var plates: Joinery = Joinery.of(Joinery.PLASTER, Color(0.98, 0.98, 1.02))
	for shelf: float in [1.23, 1.63]:
		for i: int in 4:
			plates.pole(Vector3(-0.45 + i * 0.3, shelf + 0.13, 0.1), Vector3(-0.45 + i * 0.3, shelf + 0.14, 0.125), 0.125)
	hang(plates.built("Plates"), &"east", -0.75, 0.0, 0.0)
	block(Vector3(0.6, 2.0, 1.4), against(&"east", -0.75, 0.0, 0.25))
