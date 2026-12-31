class_name MillLoft
extends MillRoom

const EAVES: float = 1.75
const RIDGE: float = 3.7
const BELL: Vector3 = Vector3(-1.5, 0.0, -1.7)
const BELL_ROPE: Vector3 = Vector3(-0.85, 0.0, -1.6)
const BELL_STOOL: Vector3 = Vector3(-2.2, 0.0, -1.7)
const DESK: Vector3 = Vector3(-2.75, 0.0, 0.7)
const MILLSTONES: Vector3 = Vector3(-0.1, 0.0, 0.75)
const BRAKE: Vector3 = Vector3(2.45, 0.0, 0.65)
const BRAKE_PAPER_AT: float = 1.0
const GEAR: Vector3 = Vector3(3.2, 1.15, -0.1)
const LIFT_AT: float = 1.8
const BELL_HEIGHT: float = 2.15
const GEAR_TEETH: int = 20
const COG_SIZE: Vector3 = Vector3(0.12, 0.09, 0.14)
const DRUM_TURNS: float = 3.0
const GEAR_RADIUS: float = 0.75
const STONE_TURNS: float = 2.4
const BRAKE_LEAN: float = 0.5

var works: MillWorks
var story: MillStory
var lift: BasketLift
var bell: Node3D

var _gear: Node3D
var _missing_cog: Node3D
var _drum: Node3D
var _stone: Node3D
var _lever: Node3D
var _lean: float = BRAKE_LEAN


func _init(mill_works: MillWorks, mill_story: MillStory) -> void:
	super()
	works = mill_works
	story = mill_story


func _ready() -> void:
	raise(EAVES, Joinery.WOOD, Color(1.0, 0.86, 0.7))
	_raise_the_roof()
	_hang_the_bell()
	_set_the_millstones()
	_build_the_gears_and_the_brake()
	_open_the_hatch()
	_furnish_the_corner_of_aubin()
	lift = BasketLift.new(works, story, true)
	hang(lift, &"east", LIFT_AT, 0.0, 0.0)
	block(Vector3(0.9, 3.0, 1.0), against(&"east", LIFT_AT, 0.0, 0.4))
	light_from(Vector3(-1.0, 2.3, 0.6), 1.2, 7.5)


func _process(delta: float) -> void:
	super(delta)
	_gear.rotation.x = -works.wheel_angle
	_missing_cog.visible = works.gear_is_whole
	_drum.rotation.x = works.basket * DRUM_TURNS * TAU
	_stone.rotation.y = works.wheel_angle * STONE_TURNS
	_lean = move_toward(_lean, BRAKE_LEAN if works.brake_on else -BRAKE_LEAN, 1.6 * delta)
	_lever.rotation.x = _lean


func ring() -> void:
	var swing: Tween = bell.create_tween()
	for angle: float in [0.5, -0.42, 0.3, -0.2, 0.1, 0.0]:
		swing.tween_property(bell, "rotation:z", angle, 0.32).set_trans(Tween.TRANS_SINE)


func _raise_the_roof() -> void:
	var paint: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, Joinery.WOOD, 2.0)
	paint.set_shader_parameter(&"tint", Color(0.8, 0.64, 0.52))
	var brush: SurfaceTool = SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	brush.set_smooth_group(-1)
	var half: Vector2 = SIZE * 0.5
	for side: float in [-1.0, 1.0]:
		_fill(brush, [Vector3(side * half.x, RIDGE, 0.0), Vector3(-side * half.x, RIDGE, 0.0), Vector3(-side * half.x, EAVES, side * half.y), Vector3(side * half.x, EAVES, side * half.y)])
		_fill(brush, [Vector3(side * half.x, EAVES, -side * half.y), Vector3(side * half.x, RIDGE, 0.0), Vector3(side * half.x, EAVES, side * half.y)])
	brush.generate_normals()
	add_child(MillRoom._plane(brush.commit(), paint, Transform3D.IDENTITY))
	var beams: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	beams.beam(Vector3(-half.x, RIDGE - 0.1, 0.0), Vector3(half.x, RIDGE - 0.1, 0.0), 0.2)
	add_child(beams.built("Ridge"))


static func _fill(brush: SurfaceTool, corners: Array[Vector3]) -> void:
	for i: int in range(1, corners.size() - 1):
		for corner: Vector3 in [corners[0], corners[i], corners[i + 1]]:
			brush.add_vertex(corner)


func _hang_the_bell() -> void:
	var beam: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for x: float in [-0.55, 0.55]:
		beam.beam(Vector3(x, 0.0, 0.0), Vector3(x, BELL_HEIGHT + 0.12, 0.0), 0.1)
	beam.beam(Vector3(-0.65, BELL_HEIGHT + 0.12, 0.0), Vector3(0.65, BELL_HEIGHT + 0.12, 0.0), 0.12)
	stand(beam.built("BellFrame"), Vector3(BELL.x, 0.0, BELL.z))
	bell = Node3D.new()
	bell.name = "Bell"
	bell.add_child(Joinery.of(Joinery.PLASTER, Color(0.82, 0.78, 0.5)).pole(Vector3(0.0, -0.5, 0.0), Vector3(0.0, -0.38, 0.0), 0.27, 0.2) \
			.pole(Vector3(0.0, -0.38, 0.0), Vector3(0.0, -0.1, 0.0), 0.2, 0.13).pole(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.0, 0.0), 0.05).pole(Vector3(0.0, -0.58, 0.0), Vector3(0.0, -0.46, 0.0), 0.05).built("Bronze"))
	stand(bell, Vector3(BELL.x, BELL_HEIGHT, BELL.z))
	stand(Joinery.of(Joinery.PLASTER, Color(0.75, 0.62, 0.45)).pole(Vector3(0.0, 0.7, 0.0), Vector3(-0.3, BELL_HEIGHT, 0.0), 0.018).pole(Vector3(0.0, 0.6, 0.0), Vector3(0.0, 0.72, 0.0), 0.04).built("Rope"), Vector3(BELL_ROPE.x, 0.0, BELL.z))
	var stool: Node3D = Node3D.new()
	stool.add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).board(Vector3(0.42, 0.05, 0.36), Vector3(0.0, 0.5, 0.0)).beam(Vector3(-0.15, 0.0, 0.0), Vector3(-0.1, 0.5, 0.0), 0.06).beam(Vector3(0.15, 0.0, 0.0), Vector3(0.1, 0.5, 0.0), 0.06).built("Stool"))
	var word: Node3D = WrittenPaper.of(Vector2(0.24, 0.3), Palette.TERRACOTTA)
	word.position.y = 0.535
	word.rotation.y = 0.25
	stool.add_child(word)
	var ribbon: RedRibbon = RedRibbon.new()
	ribbon.position = Vector3(0.0, 0.5, 0.2)
	stool.add_child(ribbon)
	stand(stool, Vector3(BELL.x - 0.1, 0.0, BELL.z))
	block(Vector3(1.3, 1.0, 0.4), Vector3(BELL.x, 0.0, BELL.z - 0.05))


func _set_the_millstones() -> void:
	var bed: Node3D = Node3D.new()
	bed.name = "Millstones"
	bed.add_child(Joinery.of(Joinery.STONE, Joinery.CREAM, 1.4).pole(Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.6, 0.0), 0.8).built("BedStone"))
	bed.add_child(Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3.ZERO, Vector3(0.0, 0.3, 0.0), 0.95).built("Tub"))
	_stone = Node3D.new()
	_stone.add_child(Joinery.of(Joinery.STONE, Color(1.05, 1.02, 0.98), 1.1).pole(Vector3(0.0, 0.62, 0.0), Vector3(0.0, 0.85, 0.0), 0.76).built("RunnerStone"))
	_stone.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).board(Vector3(0.7, 0.05, 0.09), Vector3(0.0, 0.88, 0.0)).built("Iron"))
	bed.add_child(_stone)
	var hopper: Joinery = Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD)
	hopper.pole(Vector3(0.0, 1.1, 0.0), Vector3(0.0, 1.6, 0.0), 0.12, 0.5)
	for angle: float in [0.785, 2.356, 3.927, 5.498]:
		hopper.beam(Vector3(cos(angle) * 0.86, 0.3, sin(angle) * 0.86), Vector3(cos(angle) * 0.42, 1.45, sin(angle) * 0.42), 0.06)
	bed.add_child(hopper.built("Hopper"))
	stand(bed, MILLSTONES)
	Solids.furniture(bed, [Solids.post(0.95)])


func _build_the_gears_and_the_brake() -> void:
	_gear = Node3D.new()
	_gear.name = "Gear"
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	wood.pole(Vector3(-0.3, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), 0.11)
	for i: int in GEAR_TEETH:
		var turn: float = TAU * i / GEAR_TEETH
		var out: Vector3 = Vector3(0.0, 0.0, 1.0).rotated(Vector3.RIGHT, turn)
		wood.board(Vector3(0.14, TAU * GEAR_RADIUS / GEAR_TEETH * 1.08, 0.2), out * GEAR_RADIUS, Vector3(turn, 0.0, 0.0))
		if i > 0:
			wood.board(COG_SIZE, out * (GEAR_RADIUS + 0.15), Vector3(turn, 0.0, 0.0))
		if i % 5 == 0:
			wood.beam(Vector3.ZERO, out * GEAR_RADIUS, 0.1)
	_gear.add_child(wood.built("Wood"))
	_missing_cog = cog()
	_missing_cog.position.z = GEAR_RADIUS + 0.15
	_gear.add_child(_missing_cog)
	stand(_gear, GEAR, 0.0, &"east")
	_drive_the_basket()
	block(Vector3(0.6, 2.0, GEAR_RADIUS * 2.0), Vector3(GEAR.x, 0.0, GEAR.z))
	_lever = Node3D.new()
	_lever.name = "BrakeLever"
	_lever.add_child(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(Vector3.ZERO, Vector3(0.0, 1.25, 0.0), 0.05, 0.035).built("Arm"))
	_lever.add_child(Joinery.of(Joinery.WOOD, Color(0.95, 0.4, 0.32)).pole(Vector3(0.0, 1.12, 0.0), Vector3(0.0, 1.36, 0.0), 0.055).built("Grip"))
	_pin_the_paper_of_aubin()
	stand(_lever, BRAKE + Vector3(0.45, 0.0, 0.1))
	stand(Joinery.of(Joinery.PLASTER, Joinery.IRON).board(Vector3(0.3, 0.14, 0.5), Vector3(0.0, 0.07, 0.0)).built("BrakeFoot"), BRAKE + Vector3(0.45, 0.0, 0.1))
	block(Vector3(0.3, 1.3, 0.5), BRAKE + Vector3(0.45, 0.0, 0.1))


func _pin_the_paper_of_aubin() -> void:
	var paper: Node3D = WrittenPaper.of(Vector2(0.34, 0.44), Palette.OCHRE)
	paper.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	var pinned: Node3D = Node3D.new()
	pinned.add_child(paper)
	pinned.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).pole(Vector3(0.0, 0.17, 0.0), Vector3(0.0, 0.17, 0.03), 0.014).built("Nail"))
	hang(pinned, &"east", BRAKE_PAPER_AT, 1.25, 0.02)


func _drive_the_basket() -> void:
	var from: Vector3 = Vector3(GEAR.x, 2.35, GEAR.z)
	var drum: Joinery = Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD)
	drum.pole(Vector3(-0.12, 0.0, 0.0), Vector3(0.12, 0.0, 0.0), 0.16)
	for i: int in 8:
		drum.board(COG_SIZE, Vector3(0.0, 0.0, 0.2).rotated(Vector3.RIGHT, TAU * i / 8), Vector3(TAU * i / 8, 0.0, 0.0))
	_drum = drum.built("Drum")
	stand(_drum, from, 0.0, &"east")
	stand(Joinery.of(Joinery.PLASTER, Color(0.75, 0.62, 0.45)).pole(from + Vector3(0.0, 0.1, 0.1), Vector3(GEAR.x, 2.75, LIFT_AT), 0.014).built("LiftRope"), Vector3.ZERO, 0.0, &"east")


static func cog() -> Node3D:
	return Joinery.of(Joinery.WOOD, Color(1.2, 0.9, 0.55)).board(COG_SIZE, Vector3.ZERO).built("Cog")


func floor_parts() -> Array[Rect2]:
	var hatch: Rect2 = MillStairs.HATCH
	var half: Vector2 = SIZE * 0.5
	return [Rect2(-half.x, hatch.end.y, SIZE.x, half.y - hatch.end.y), Rect2(-half.x, -half.y, hatch.position.x + half.x, hatch.size.y), Rect2(hatch.end.x, -half.y, half.x - hatch.end.x, hatch.size.y)]


func _open_the_hatch() -> void:
	var hatch: Rect2 = MillStairs.HATCH
	var beams: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for part: Rect2 in floor_parts():
		beams.board(Vector3(part.size.x, 0.09, part.size.y), Vector3(part.get_center().x, -0.055, part.get_center().y))
	add_child(beams.built("Joists"))
	var rail: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	for share: float in [0.0, 0.5, 1.0]:
		var x: float = lerpf(hatch.position.x, hatch.end.x, share)
		rail.beam(Vector3(x, 0.0, hatch.end.y), Vector3(x, 0.85, hatch.end.y), 0.07)
	rail.beam(Vector3(hatch.position.x, 0.85, hatch.end.y), Vector3(hatch.end.x, 0.85, hatch.end.y), 0.08)
	rail.beam(Vector3(hatch.position.x, 0.85, hatch.end.y), Vector3(hatch.position.x, 0.85, hatch.position.y), 0.08)
	add_child(rail.built("Rail"))
	block(Vector3(hatch.size.x, 1.0, 0.1), Vector3(hatch.get_center().x, 0.0, hatch.end.y))
	block(Vector3(0.1, 1.0, hatch.size.y), Vector3(hatch.position.x, 0.0, hatch.get_center().y))


func _furnish_the_corner_of_aubin() -> void:
	var desk: Joinery = Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD)
	desk.board(Vector3(0.6, 0.06, 1.0), Vector3(0.0, 0.76, 0.0))
	for z: float in [-0.42, 0.42]:
		desk.board(Vector3(0.5, 0.75, 0.07), Vector3(0.0, 0.38, z))
	stand(desk.built("Desk"), DESK + Vector3(-0.4, 0.0, 0.0))
	block(Vector3(0.7, 1.0, 1.0), DESK + Vector3(-0.4, 0.0, 0.0))
	var notebook: Node3D = WrittenPaper.notebook(Color(0.38, 0.42, 0.55))
	stand(notebook, DESK + Vector3(-0.4, 0.8, 0.0), PI * 0.5)
	open_a_window(&"west", 0.7, 1.25, Vector2(0.8, 0.75))
	for sack: Vector3 in [Vector3(-2.9, 0.0, 2.1), Vector3(-2.2, 0.0, 2.3), Vector3(-1.45, 0.0, 2.35)]:
		var cloth: SphereMesh = SphereMesh.new()
		cloth.radius = 0.36
		cloth.height = 0.85
		var flour: Joinery = Joinery.of(Joinery.PLASTER, Color(1.02, 0.95, 0.8))
		flour.piece(cloth, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 0.0)))
		flour.pole(Vector3(0.0, 0.7, 0.0), Vector3(0.0, 0.9, 0.0), 0.08, 0.16)
		stand(flour.built("Sack"), sack, sack.x * 3.0)
	block(Vector3(2.3, 1.0, 0.7), Vector3(-2.2, 0.0, 2.3))
