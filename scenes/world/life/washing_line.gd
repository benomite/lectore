class_name WashingLine
extends Node3D

const LENGTH: float = 2.4
const HEIGHT: float = 1.5
const THICKNESS: float = 0.2
const CLOTH_SIZE: Vector2 = Vector2(0.4, 0.55)
const SWING_RATE: float = 1.7
const SWING_ANGLE: float = 0.3
const COLORS: Array[Color] = [Color("#D9826B"), Color("#E9B96E"), Color("#7FA7C9"), Color("#FFFBF0")]
const LINE_COLOR: Color = Color("#8A6A4F")

const GUST_SECONDS: float = 2.0
const GUST_STRENGTH: float = 2.5

@export var auto_advance: bool = true

var time: float = 0.0
var cloths: Array[Node3D] = []

var _gust_left: float = 0.0


func _ready() -> void:
	for side: float in [-0.5, 0.5]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var stick: CylinderMesh = CylinderMesh.new()
		stick.top_radius = 0.03
		stick.bottom_radius = 0.04
		stick.height = HEIGHT
		stick.material = FlatPaint.of(LINE_COLOR)
		post.mesh = stick
		post.position = Vector3(side * LENGTH, HEIGHT * 0.5, 0.0)
		add_child(post)
	var rope: MeshInstance3D = MeshInstance3D.new()
	var thread: BoxMesh = BoxMesh.new()
	thread.size = Vector3(LENGTH, 0.02, 0.02)
	thread.material = FlatPaint.of(LINE_COLOR)
	rope.mesh = thread
	rope.position.y = HEIGHT
	add_child(rope)
	for i: int in COLORS.size():
		var hanger: Node3D = Node3D.new()
		hanger.name = "Cloth%d" % i
		hanger.position = Vector3((float(i) + 0.5) / COLORS.size() * LENGTH - LENGTH * 0.5, HEIGHT, 0.0)
		add_child(hanger)
		var sheet: MeshInstance3D = MeshInstance3D.new()
		var plate: BoxMesh = BoxMesh.new()
		plate.size = Vector3(CLOTH_SIZE.x, CLOTH_SIZE.y, 0.02)
		plate.material = FlatPaint.of(COLORS[i])
		sheet.mesh = plate
		sheet.position.y = -CLOTH_SIZE.y * 0.5
		hanger.add_child(sheet)
		cloths.append(hanger)
	Solids.furniture(self, [Solids.box(Vector3(LENGTH, HEIGHT, THICKNESS))])
	_swing()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	time += seconds
	_gust_left = maxf(0.0, _gust_left - seconds)
	_swing()


func flap() -> void:
	_gust_left = GUST_SECONDS


func _swing() -> void:
	var gust: float = 1.0 + GUST_STRENGTH * _gust_left / GUST_SECONDS
	for i: int in cloths.size():
		cloths[i].rotation.z = sin(time * SWING_RATE + float(i) * 1.3) * SWING_ANGLE * gust
