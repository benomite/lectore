class_name FlyingBirds
extends Node3D

const HEAVY: float = 0.03
const MAST: float = 2.5
const STRINGS: int = 4
const ROOF: float = 0.75
const HANGS: float = 0.85
const SPINS: float = 1.6
const OPENS: float = 0.3
const LAZY: float = 1.2
const COLORS: Array[Color] = [Color(0.45, 0.66, 0.86), Color(0.96, 0.72, 0.36), Color(0.92, 0.5, 0.42), Color(0.62, 0.78, 0.5)]

var part: MachinePart
var machine: Machine
var spin: float = 0.0

var _top: Node3D = Node3D.new()
var _axle: Node3D = Node3D.new()
var _strings: Array[Node3D] = []
var _puff: float = 0.0


static func at(where: Vector2, built: Machine) -> FlyingBirds:
	var birds: FlyingBirds = FlyingBirds.new()
	birds.name = "FlyingBirds"
	birds.machine = built
	birds.part = MachinePart.fixed(where, Vector2.RIGHT, HEAVY)
	birds.position = YardPlan.on_ground(where)
	return birds


func _ready() -> void:
	add_child(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(Vector3(0.6, -0.1, 0.0), Vector3(0.6, MAST, 0.0), 0.09, 0.06).beam(Vector3(0.25, -0.05, 0.0), Vector3(0.95, -0.05, 0.0), 0.12).beam(Vector3(0.6, -0.05, -0.35), Vector3(0.6, -0.05, 0.35), 0.12).built("Mast"))
	_axle.position.y = MachinePart.AXLE_HEIGHT
	_axle.add_child(Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3(-0.5, 0.0, 0.0), Vector3(0.55, 0.0, 0.0), 0.07).pole(Vector3(0.38, 0.0, 0.0), Vector3(0.46, 0.0, 0.0), 0.16).built("Axle"))
	add_child(_axle)
	_top.position = Vector3(0.6, MAST, 0.0)
	_top.add_child(Joinery.of(Joinery.PLASTER, Color(0.98, 0.86, 0.66)).pole(Vector3.ZERO, Vector3.UP * 0.35, ROOF, 0.05).built("Roof"))
	add_child(_top)
	for i: int in STRINGS:
		var string: Node3D = Node3D.new()
		string.rotation.y = TAU * i / STRINGS
		string.position = Vector3(ROOF - 0.08, 0.02, 0.0).rotated(Vector3.UP, string.rotation.y)
		string.add_child(Joinery.of(Joinery.PLASTER, PartShapes.HEMP).pole(Vector3.DOWN * HANGS, Vector3.ZERO, 0.012).built("String"))
		string.add_child(_wooden_bird(COLORS[i]))
		_top.add_child(string)
		_strings.append(string)
	var mast: CollisionShape3D = Solids.post(0.2)
	mast.position.x = 0.6
	Solids.furniture(self, [mast])


func _process(delta: float) -> void:
	_axle.rotation.x = part.angle
	_puff = move_toward(_puff, 0.0, delta * LAZY * 0.6)
	spin = lerpf(spin, maxf(absf(machine.speed_of(part)) * SPINS, _puff), 1.0 - exp(-LAZY * delta))
	_top.rotation.y -= spin * delta
	for string: Node3D in _strings:
		string.rotation.z = atan(spin * spin * OPENS * 0.25)


func push_by_hand() -> void:
	_puff = 2.6


static func _wooden_bird(feathers: Color) -> MeshInstance3D:
	var body: SphereMesh = SphereMesh.new()
	body.radius = 0.1
	body.height = 0.2
	var wood: Joinery = Joinery.of(Joinery.WOOD, feathers)
	wood.piece(body, Transform3D(Basis.from_scale(Vector3(0.8, 0.8, 1.7)), Vector3.DOWN * HANGS))
	wood.piece(body, Transform3D(Basis.from_scale(Vector3(0.65, 0.65, 0.65)), Vector3(0.0, -HANGS + 0.07, 0.17)))
	wood.board(Vector3(0.52, 0.02, 0.17), Vector3(0.0, -HANGS + 0.03, -0.01))
	wood.board(Vector3(0.13, 0.02, 0.18), Vector3(0.0, -HANGS + 0.02, -0.23))
	return wood.pole(Vector3(0.0, -HANGS + 0.06, 0.22), Vector3(0.0, -HANGS + 0.06, 0.3), 0.022, 0.004).built("Bird")
