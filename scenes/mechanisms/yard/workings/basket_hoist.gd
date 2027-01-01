class_name BasketHoist
extends Node3D

signal arrived

const HEAVY: float = 1.8
const TALL: float = 3.5
const LOWEST: float = 0.05
const HIGHEST: float = 2.35
const DRUM: float = 0.16
const LIFTS: float = 1.6
const RESTS_FOR: float = 2.5
const COMES_DOWN: float = 0.7
const ARM: float = 1.1

var part: MachinePart
var machine: Machine
var lifted: float = 0.0

var _basket: Node3D = Node3D.new()
var _drum: Node3D = Node3D.new()
var _rope: RopeLine = RopeLine.new()
var _rests: float = 0.0
var _is_coming_down: bool = false


static func at(where: Vector2, built: Machine) -> BasketHoist:
	var hoist: BasketHoist = BasketHoist.new()
	hoist.name = "BasketHoist"
	hoist.machine = built
	hoist.part = MachinePart.fixed(where, Vector2.RIGHT, HEAVY)
	hoist.position = YardPlan.on_ground(where)
	return hoist


func _ready() -> void:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.38, 0.38]:
		wood.beam(Vector3(0.7, -0.1, side), Vector3(0.7, TALL, side), 0.15)
	wood.beam(Vector3(0.7, TALL - 0.06, -0.55), Vector3(0.7, TALL - 0.06, 0.55), 0.14)
	wood.beam(Vector3(0.55, TALL, 0.0), Vector3(0.7 + ARM + 0.2, TALL, 0.0), 0.14)
	wood.beam(Vector3(0.7, TALL - 0.9, 0.0), Vector3(0.7 + ARM * 0.7, TALL - 0.05, 0.0), 0.09)
	wood.beam(Vector3(0.7, MachinePart.AXLE_HEIGHT - 0.14, -0.4), Vector3(0.7, MachinePart.AXLE_HEIGHT - 0.14, 0.4), 0.1)
	add_child(wood.built("Gallows"))
	_drum.position.y = MachinePart.AXLE_HEIGHT
	_drum.add_child(Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3(-0.5, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.07).pole(Vector3(0.4, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), DRUM).board(Vector3(0.05, 0.5, 0.08), Vector3(0.38, 0.0, 0.0)).built("Drum"))
	add_child(_drum)
	_basket.add_child(_woven().built("Basket"))
	_basket.add_child(Joinery.of(Joinery.STONE, Joinery.CREAM).piece(_stone(0.2), Transform3D(Basis.IDENTITY, Vector3(-0.12, 0.42, 0.05))).piece(_stone(0.17), Transform3D(Basis.IDENTITY, Vector3(0.14, 0.42, 0.1))).piece(_stone(0.18), Transform3D(Basis.IDENTITY, Vector3(0.05, 0.45, -0.14))).built("Stones"))
	add_child(_basket)
	add_child(_rope)
	var post: CollisionShape3D = Solids.box(Vector3(0.3, 2.0, 1.0))
	post.position.x = 0.7
	Solids.furniture(self, [post])


func _process(delta: float) -> void:
	_drum.rotation.x = part.angle
	_move(delta)
	_basket.position = Vector3(0.7 + ARM, lerpf(LOWEST, HIGHEST, lifted), 0.0)
	var hook: Vector3 = Vector3(0.7 + ARM, TALL - 0.08, 0.0)
	_rope.stretch([[Vector3(0.9, MachinePart.AXLE_HEIGHT + DRUM, 0.0), hook], [hook, _basket.position + Vector3.UP * 0.95]])


func _move(delta: float) -> void:
	if _is_coming_down:
		lifted = move_toward(lifted, 0.0, COMES_DOWN * delta)
		_is_coming_down = lifted > 0.0
	elif lifted >= 1.0:
		_rests += delta
		if _rests > RESTS_FOR:
			_rests = 0.0
			_is_coming_down = true
	else:
		var wound: float = absf(machine.speed_of(part)) * DRUM * LIFTS * delta / (HIGHEST - LOWEST)
		lifted = move_toward(lifted, 1.0, wound) if wound > 0.0 else move_toward(lifted, 0.0, COMES_DOWN * delta)
		if lifted >= 1.0:
			arrived.emit()


static func _woven() -> Joinery:
	var wicker: Joinery = Joinery.of(Joinery.WOOD, Color(1.0, 0.8, 0.5))
	for i: int in 14:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 14)
		wicker.beam(out * 0.28, out * 0.38 + Vector3.UP * 0.45, 0.06)
	for height: float in [0.04, 0.24, 0.44]:
		var hoop: TorusMesh = TorusMesh.new()
		hoop.inner_radius = 0.27 + height * 0.22
		hoop.outer_radius = hoop.inner_radius + 0.05
		wicker.piece(hoop, Transform3D(Basis.IDENTITY, Vector3.UP * height))
	wicker.pole(Vector3.ZERO, Vector3.UP * 0.05, 0.28)
	wicker.pole(Vector3(-0.38, 0.45, 0.0), Vector3(0.0, 0.95, 0.0), 0.02)
	return wicker.pole(Vector3(0.38, 0.45, 0.0), Vector3(0.0, 0.95, 0.0), 0.02)


static func _stone(radius: float) -> SphereMesh:
	var stone: SphereMesh = SphereMesh.new()
	stone.radius = radius
	stone.height = radius * 1.7
	stone.radial_segments = 10
	stone.rings = 5
	return stone
