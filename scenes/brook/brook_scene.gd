class_name BrookScene
extends Control

const ARRIVAL_YAW: float = -0.15
const ARRIVAL_TILT: float = 0.3
const WHEEL_CARRIES: float = 13.0
const BROOK_CARRIES: float = 9.0
const BELL_CARRIES: float = 18.0
const LEAVING_NOTE: String = "On s'arrête là ?\n\nÉchap encore une fois pour quitter."

var ground: MovingGround = MovingGround.new()
var surface: BrookSurface
var land: BrookLand
var hand: BrookHand
var wheel: OldWheel
var fish: BrookFish
var flowers: ThirstyFlowers
var page: ReadingPage

var _writings: Array[Curiosity] = []
var _is_leaving: bool = false

@onready var _world: SubViewport = $WorldView/World
@onready var _postman: Postman = $WorldView/World/Postman
@onready var _camera: FreeCamera = $WorldView/World/Camera


func _ready() -> void:
	_lay_the_land()
	_welcome_the_postman()
	_let_things_live()
	_give_him_hands()
	_leave_the_notebook()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func postman() -> Postman:
	return _postman


func act() -> void:
	if page.visible:
		return
	var writing: Curiosity = Curiosity.nearest(_writings, _postman.global_position) if hand.held == null else null
	if writing != null and hand.stone_at_hand() == null:
		writing.touch(_postman)
	else:
		hand.use()


func _process(_delta: float) -> void:
	_let_the_place_sound()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_camera.turn_with_the_mouse((event as InputEventMouseMotion).relative)
	elif event.is_action_pressed(&"interact") or MillScene.is_click(event):
		act()
	elif event.is_action_pressed(&"cancel"):
		_open([{"words": LEAVING_NOTE, "hand": "printed"}])
		_is_leaving = true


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


func _lay_the_land() -> void:
	surface = BrookSurface.of(ground)
	_world.add_child(surface)
	land = BrookLand.around(ground)
	_world.add_child(land)


func _welcome_the_postman() -> void:
	var spot: Vector2 = BrookPlan.spot("arrival")
	_postman.walk_height = ground.height_at
	_postman.water_depth = ground.depth_at
	_postman.global_position = Vector3(spot.x, ground.height_at(spot), spot.y)
	_postman.character().face_at_once(Vector3.FORWARD)
	_camera.target = _postman
	_camera.surface_at = func(where: Vector2) -> float: return ground.height_at(where) + ground.depth_at(where)
	_camera.look_from(ARRIVAL_YAW, ARRIVAL_TILT)
	_camera.arrive()


func _let_things_live() -> void:
	wheel = OldWheel.in_the(ground)
	fish = BrookFish.of(ground, _postman)
	flowers = ThirstyFlowers.along(ground)
	for living: Node3D in [wheel, fish, flowers, DriftingLeaves.of(ground, _postman)]:
		_world.add_child(living)
	wheel.struck.connect(func() -> void:
		if wheel.global_position.distance_to(_postman.global_position) < BELL_CARRIES:
			Sound.play_sfx(&"mill_bell"))


func _give_him_hands() -> void:
	hand = BrookHand.of(_postman, _camera, surface)
	_world.add_child(hand)
	var chance: int = 0
	for spot: Vector2 in VillagePlan.points(BrookPlan.map["fallen_dam"]) + VillagePlan.points(BrookPlan.map["stones"]):
		hand.strew(BrookStone.shaped(chance), spot)
		chance += 1
	hand.took_earth.connect(_answer_at.bind(&"rustle"))
	hand.took_stone.connect(_answer_at.bind(&"pickup"))
	hand.put_down.connect(_answer_at.bind(&"knock"))


func _answer_at(spot: Vector2, dry_sound: StringName) -> void:
	land.cut_the_grass(spot, MovingGround.SPADE_REACH)
	var is_wet: bool = ground.depth_at(spot) > 0.03
	Sound.play_sfx(&"plop" if is_wet else dry_sound)
	if is_wet:
		surface.ripple_from(Vector3(spot.x, 0.0, spot.y), 0.1)


func _leave_the_notebook() -> void:
	page = ReadingPage.new()
	page.closed.connect(_go_on)
	add_child(page)
	var spot: Vector2 = BrookPlan.spot("notebook")
	var stump: MeshInstance3D = Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.5, 0.0), 0.36, 0.3).built("Stump")
	stump.position = Vector3(spot.x, ground.height_at(spot), spot.y)
	var notebook: Node3D = WrittenPaper.notebook(Palette.TERRACOTTA)
	notebook.position.y = 0.52
	stump.add_child(notebook)
	_world.add_child(stump)
	Solids.furniture(stump, [Solids.post(0.32)])
	_write(stump.position, BrookPlan.map["notebook_pages"])


func _write(where: Vector3, words: Array) -> void:
	var pages: Array[Dictionary] = []
	for sheet: String in words:
		pages.append({"words": sheet, "hand": "aubin"})
	var reading: Curiosity = Curiosity.sign_to_read(&"notebook", -0.1, func() -> String:
		_open(pages)
		return "")
	reading.position = where
	_world.add_child(reading)
	_writings.append(reading)


func _open(pages: Array[Dictionary]) -> void:
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_camera.is_held = true
	Sound.play_sfx(&"page")
	page.open(pages)


func _go_on() -> void:
	_is_leaving = false
	_postman.controlled = true
	_camera.is_held = false


func _let_the_place_sound() -> void:
	var here: Vector2 = Vector2(_postman.global_position.x, _postman.global_position.z)
	Sound.start_ambience()
	Sound.set_river_gain(clampf(1.0 - BrookPlan.distance_to_brook(here) / BROOK_CARRIES, 0.15, 1.0))
	Sound.set_wheel_gain(clampf(1.0 - wheel.global_position.distance_to(_postman.global_position) / WHEEL_CARRIES, 0.0, 1.0) * wheel.speed / OldWheel.FASTEST)
	Sound.hush_the_music(true)
