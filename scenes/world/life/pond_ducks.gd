class_name PondDucks
extends Node3D

const COUNT: int = 3
const COURSE_LENGTH: float = 7.0
const SWIM_SPEED: float = 0.35
const BOB: float = 0.03
const BOB_RATE: float = 2.0
const HOP_HEIGHT: float = 0.4
const HOP_SECONDS: float = 0.6
const SPREAD: float = 0.7
const BODY_COLOR: Color = Color("#F2D46B")
const BEAK_COLOR: Color = Color("#E08A3C")

@export var auto_advance: bool = true

var time: float = 0.0
var ducks: Array[Node3D] = []

var _hop_left: float = 0.0


func _ready() -> void:
	for i: int in COUNT:
		var duck: Node3D = Node3D.new()
		duck.name = "Duck%d" % i
		add_child(duck)
		_add_part(duck, SphereMesh.new(), BODY_COLOR, Vector3(0.0, 0.1, 0.0), Vector3(1.0, 0.8, 1.5) * 0.28)
		_add_part(duck, SphereMesh.new(), BODY_COLOR, Vector3(0.0, 0.3, 0.2), Vector3.ONE * 0.16)
		_add_part(duck, BoxMesh.new(), BEAK_COLOR, Vector3(0.0, 0.28, 0.34), Vector3(0.1, 0.04, 0.12))
		ducks.append(duck)
	_place()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	time += seconds
	_hop_left = maxf(0.0, _hop_left - seconds)
	_place()


func startle() -> void:
	_hop_left = HOP_SECONDS


func is_hopping() -> bool:
	return _hop_left > 0.0


func swim_progress(duck_index: int) -> float:
	return pingpong(time * SWIM_SPEED + float(duck_index) * 1.7, COURSE_LENGTH)


func _place() -> void:
	var hop: float = sin(PI * (1.0 - _hop_left / HOP_SECONDS)) * HOP_HEIGHT if is_hopping() else 0.0
	for i: int in ducks.size():
		var duck: Node3D = ducks[i]
		var heading_back: bool = fposmod(time * SWIM_SPEED + float(i) * 1.7, 2.0 * COURSE_LENGTH) > COURSE_LENGTH
		duck.position = Vector3((float(i) - 1.0) * SPREAD, sin(time * BOB_RATE + float(i)) * BOB + hop, swim_progress(i))
		duck.rotation.y = PI if heading_back else 0.0


func _add_part(duck: Node3D, mesh: Mesh, color: Color, at: Vector3, size: Vector3) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	mesh.material = FlatPaint.of(color)
	part.mesh = mesh
	part.position = at
	part.scale = size
	duck.add_child(part)
