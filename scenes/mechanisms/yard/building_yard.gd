class_name BuildingYard
extends Control

const ARRIVAL_YAW: float = 0.35
const ARRIVAL_TILT: float = 0.3
const ROOM_FOR_THE_POSTMAN: float = 0.38
const WHEEL_CARRIES: float = 16.0
const BROOK_CARRIES: float = 12.0
const LEAVING_NOTE: String = "On s'arrête là ?\n\nÉchap encore une fois pour quitter."

var machine: Machine
var hand: BuildingHand
var bell: PulledBell
var hoist: BasketHoist
var birds: FlyingBirds
var swing: PulledSwing
var page: ReadingPage

var _toys: Array[Curiosity] = []
var _is_leaving: bool = false

@onready var _world: SubViewport = $WorldView/World
@onready var _postman: Postman = $WorldView/World/Postman
@onready var _camera: FreeCamera = $WorldView/World/Camera


func _ready() -> void:
	_lay_the_land()
	_set_up_the_machine()
	_welcome_the_postman()
	_lay_out_the_stock()
	_leave_the_writings()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func postman() -> Postman:
	return _postman


func act() -> void:
	if page.visible:
		return
	var toy: Curiosity = _toy_looked_at()
	if toy != null:
		toy.touch(_postman)
	else:
		hand.use()


func _toy_looked_at() -> Curiosity:
	var toy: Curiosity = Curiosity.nearest(_toys, _postman.global_position) if hand.held == null else null
	var piece: Node3D = hand.at_hand()
	if toy == null or piece == null:
		return toy
	var looked_at: Vector2 = hand.just_ahead()
	return toy if looked_at.distance_to(Vector2(toy.global_position.x, toy.global_position.z)) < piece.gap_to(looked_at) else null


func _process(delta: float) -> void:
	machine.advance(delta)
	_look_at_what_matters()
	_let_the_place_sound()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_camera.turn_with_the_mouse((event as InputEventMouseMotion).relative)
	elif event.is_action_pressed(&"interact") or MillScene.is_click(event):
		act()
	elif event.is_action_pressed(&"cancel") or _is_right_click(event):
		if not hand.let_go() and not _is_right_click(event):
			_offer_to_leave()


func _input(event: InputEvent) -> void:
	if _is_leaving and event.is_action_pressed(&"cancel"):
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.stop_ambience()
	Sound.set_wheel_gain(0.0)


static func _is_right_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT


func _lay_the_land() -> void:
	var land: YardLand = YardLand.new()
	land.name = "Land"
	_world.add_child(land)
	land.keep_the_ink_above(($WorldView/World/Camera/InkLines as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial)


func _set_up_the_machine() -> void:
	machine = Machine.new(MachinePart.fixed(YardPlan.points([YardPlan.map["wheel"]["axle"]])[0], Vector2.RIGHT))
	var wheel: BrookWheel = BrookWheel.driving(machine)
	var where: Vector2 = YardPlan.points([YardPlan.map["wheel"]["at"]])[0]
	wheel.position = Vector3(where.x, 0.0, where.y)
	_world.add_child(wheel)
	bell = PulledBell.at(YardPlan.spot("belfry"))
	swing = PulledSwing.at(YardPlan.spot("swing"))
	hoist = BasketHoist.at(YardPlan.spot("hoist"), machine)
	birds = FlyingBirds.at(YardPlan.spot("birds"), machine)
	for working: Node3D in [bell, swing, hoist, birds]:
		_world.add_child(working)
	machine.points.append_array([bell.point, swing.point])
	machine.add(hoist.part)
	machine.add(birds.part)
	bell.rang.connect(Sound.play_sfx.bind(&"mill_bell"))
	hoist.arrived.connect(Sound.play_sfx.bind(&"knock"))
	machine.set_going.connect(Sound.play_sfx.bind(&"crank"))
	machine.stalled.connect(Sound.play_sfx.bind(&"door"))
	_toys = [
		_toy(&"belfry", bell.position, bell.pull_by_hand.unbind(1)), _toy(&"swing", swing.position, swing.push.unbind(1)),
		_toy(&"birds", birds.position + Vector3.RIGHT * 0.6, birds.push_by_hand.unbind(1)),
	]


func _toy(kind: StringName, where: Vector3, answer: Callable) -> Curiosity:
	var toy: Curiosity = Curiosity.of(kind).reacting(answer)
	toy.position = where
	_world.add_child(toy)
	return toy


func _welcome_the_postman() -> void:
	_postman.walk_height = YardPlan.height_at
	_postman.water_depth = YardPlan.depth_at
	_postman.global_position = YardPlan.on_ground(YardPlan.spot("arrival"))
	_postman.character().face_at_once(Vector3.FORWARD)
	_camera.target = _postman
	_camera.surface_at = func(where: Vector2) -> float: return YardPlan.height_at(where) + YardPlan.depth_at(where)
	_camera.look_from(ARRIVAL_YAW, ARRIVAL_TILT)
	_camera.arrive()


func _lay_out_the_stock() -> void:
	hand = BuildingHand.of(_postman, _camera, machine)
	hand.may_stand = may_stand
	_world.add_child(hand)
	for written: Array in YardPlan.map["stock"]:
		hand.lay(StringName(written[0]), YardPlan.on_ground(Vector2(written[1], written[2])), written[3])
	hand.took.connect(Sound.play_sfx.bind(&"pickup"))
	hand.placed.connect(Sound.play_sfx.bind(&"knock"))
	hand.tied.connect(Sound.play_sfx.bind(&"rustle"))
	hand.refused.connect(Sound.play_sfx.bind(&"plop"))


func _leave_the_writings() -> void:
	page = ReadingPage.new()
	page.closed.connect(_go_on)
	add_child(page)
	var desk: Node3D = Joinery.of(Joinery.WOOD, Joinery.OAK).board(Vector3(0.8, 0.06, 0.55), Vector3(0.0, 0.8, 0.0), Vector3(0.25, 0.0, 0.0)).pole(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.8, 0.0), 0.06).built("Desk")
	desk.position = YardPlan.on_ground(YardPlan.spot("notebook"))
	var notebook: Node3D = WrittenPaper.notebook(Palette.TERRACOTTA)
	notebook.transform = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, 0.84, 0.0))
	desk.add_child(notebook)
	_world.add_child(desk)
	Solids.furniture(desk, [Solids.post(0.3)])
	_write(&"notebook", desk.position, YardPlan.map["notebook_pages"], "aubin")
	var note: Node3D = WrittenPaper.of(Vector2(0.24, 0.3), Palette.RIVER_BLUE)
	note.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hoist.position + Vector3(0.7, 1.45, 0.49))
	_world.add_child(note)
	_write(&"hoist_note", hoist.position + Vector3(0.7, 0.0, 0.6), [YardPlan.map["hoist_note"]], "louise")


func _write(kind: StringName, where: Vector3, words: Array, written_by: String) -> void:
	var pages: Array[Dictionary] = []
	for sheet: String in words:
		pages.append({"words": sheet, "hand": written_by})
	var reading: Curiosity = Curiosity.sign_to_read(kind, 0.0, func() -> String:
		_open(pages)
		return "")
	reading.position = where
	_world.add_child(reading)
	_toys.append(reading)


func _open(pages: Array[Dictionary]) -> void:
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_camera.is_held = true
	Sound.play_sfx(&"page")
	page.open(pages)


func _offer_to_leave() -> void:
	_open([{"words": LEAVING_NOTE, "hand": "printed"}])
	_is_leaving = true


func _go_on() -> void:
	_is_leaving = false
	_postman.controlled = true
	_camera.is_held = false


func may_stand(part: MachinePart) -> bool:
	var ground: Rect2 = part.footprint()
	var here: Vector2 = Vector2(_postman.global_position.x, _postman.global_position.z)
	if not YardPlan.bounds().encloses(ground) or ground.grow(ROOM_FOR_THE_POSTMAN).has_point(here):
		return false
	for corner: Vector2 in [ground.position, ground.end, Vector2(ground.position.x, ground.end.y), Vector2(ground.end.x, ground.position.y), part.spot]:
		if YardPlan.distance_to_water(corner) < 0.0:
			return false
	return not _stands_in_the_way(ground)


func _stands_in_the_way(ground: Rect2) -> bool:
	var trunks: Array[Vector2] = [YardPlan.spot("belfry") + Vector2(-0.75, -0.7), YardPlan.spot("belfry") + Vector2(0.75, -0.7), YardPlan.spot("notebook"), YardPlan.spot("birds") + Vector2(0.6, 0.0), YardPlan.spot("hoist") + Vector2(0.7, 0.0)]
	for kind: String in YardPlan.map["trees"]:
		trunks.append_array(YardPlan.points(YardPlan.map["trees"][kind]))
	return trunks.any(func(trunk: Vector2) -> bool: return ground.grow(0.15).has_point(trunk))


func _look_at_what_matters() -> void:
	var toy: Curiosity = _toy_looked_at()
	var thing: Node3D = hand.at_hand() if hand.held == null else null
	if toy != null:
		_postman.character().look_toward(toy.global_position)
	elif thing is BuildingPiece:
		_postman.character().look_toward(thing.global_position)
	else:
		_postman.character().look_ahead()


func _let_the_place_sound() -> void:
	var here: Vector2 = Vector2(_postman.global_position.x, _postman.global_position.z)
	Sound.start_ambience()
	Sound.set_river_gain(clampf(1.0 - YardPlan.distance_to_brook(here) / BROOK_CARRIES, 0.12, 1.0))
	Sound.set_wheel_gain(clampf(1.0 - here.distance_to(Vector2(-8.0, 0.0)) / WHEEL_CARRIES, 0.0, 1.0) * machine.speed / Machine.WHEEL_SPEED)
	Sound.hush_the_music(true)
