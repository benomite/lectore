class_name BellPost
extends Node3D

const POST_HEIGHT: float = 1.7
const POST_RADIUS: float = 0.15
const RING_SECONDS: float = 1.2
const SWING_RATE: float = 14.0
const SWING_ANGLE: float = 0.6
const POST_COLOR: Color = Color("#8A6A4F")
const BELL_COLOR: Color = Color("#E9B96E")

@export var auto_advance: bool = true

var bell: Node3D

var _ring_left: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	post.name = "Post"
	var stick: CylinderMesh = CylinderMesh.new()
	stick.top_radius = 0.06
	stick.bottom_radius = 0.08
	stick.height = POST_HEIGHT
	stick.material = FlatPaint.of(POST_COLOR)
	post.mesh = stick
	post.position.y = POST_HEIGHT * 0.5
	add_child(post)
	Solids.furniture(self, [Solids.post(POST_RADIUS)])
	bell = Node3D.new()
	bell.name = "Bell"
	bell.position.y = POST_HEIGHT
	add_child(bell)
	var dome: MeshInstance3D = MeshInstance3D.new()
	var shell: SphereMesh = SphereMesh.new()
	shell.radius = 0.2
	shell.height = 0.34
	shell.material = FlatPaint.of(BELL_COLOR)
	dome.mesh = shell
	dome.position.y = -0.15
	bell.add_child(dome)


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	_time += seconds
	_ring_left = maxf(0.0, _ring_left - seconds)
	bell.rotation.z = sin(_time * SWING_RATE) * SWING_ANGLE * (_ring_left / RING_SECONDS)


func ring() -> void:
	_ring_left = RING_SECONDS


func is_ringing() -> bool:
	return _ring_left > 0.0
