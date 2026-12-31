class_name Walker
extends Node3D
## Le bonhomme : il marche sur la colline, patauge dans la riviere, et porte devant lui ce qu'il tient.

const PACE: float = 4.6
const IN_WATER: float = 0.55
const STRIDE: float = 8.0
const DEEPEST: float = -0.62

var solid: Array[Vector3] = []

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _held: Node3D
var _held_kind: int = -1
var _step: float = 0.0
var _facing: float = 0.0


func _ready() -> void:
	Craft.tube(self, Vector3(0.0, 0.62, 0.0), Vector3(0.0, 1.22, 0.0), 0.25, Color("47678f"), 0.19)
	Craft.ball(self, 0.2, Vector3(0.0, 1.42, 0.0), Color("e8b48d"))
	Craft.ball(self, 0.215, Vector3(0.0, 1.5, -0.02), Color("6d4326"), 0.75)
	Craft.tube(self, Vector3(0.0, 1.56, 0.0), Vector3(0.0, 1.66, 0.0), 0.24, Color("3d5a80"), 0.22)
	Craft.box(self, Vector3(0.3, 0.03, 0.18), Vector3(0.0, 1.57, 0.24), Color("3d5a80"))
	for side: float in [-1.0, 1.0]:
		_legs.append(_limb(Vector3(side * 0.11, 0.66, 0.0), 0.64, 0.085, Color("8a6a4a")))
		_arms.append(_limb(Vector3(side * 0.27, 1.16, 0.0), 0.5, 0.06, Color("47678f")))
	position = Hill.ground(Start.ARRIVAL)


func walk(wanted: Vector3, delta: float) -> void:
	var here: float = Hill.height(position.x, position.z)
	var stride: Vector3 = wanted.limit_length(1.0) * PACE * (IN_WATER if here < -0.1 else 1.0) * delta
	if stride.length() > 0.0001:
		_facing = lerp_angle(_facing, atan2(stride.x, stride.z), minf(1.0, delta * 12.0))
		for way: Vector3 in [stride, Vector3(stride.x, 0.0, 0.0), Vector3(0.0, 0.0, stride.z)]:
			if way.length() > 0.0001 and _can_go(position, way):
				position += way
				_step += way.length() * STRIDE * 0.35
				break
	position.y = lerpf(position.y, maxf(Hill.height(position.x, position.z), DEEPEST), minf(1.0, delta * 18.0))
	rotation.y = _facing
	var swing: float = sin(_step) * 0.65 * minf(1.0, wanted.length())
	for i: int in 2:
		_legs[i].rotation.x = swing * (1.0 if i == 0 else -1.0)
		_arms[i].rotation.x = -1.35 if _held != null else -swing * (1.0 if i == 0 else -1.0)


func _can_go(from: Vector3, way: Vector3) -> bool:
	var ahead: Vector3 = from + way.normalized() * 0.3
	var next: Vector3 = from + way
	if not Hill.inside(next) or not climbs(Hill.height(from.x, from.z), Hill.height(ahead.x, ahead.z), 0.3):
		return false
	for block: Vector3 in solid:
		var gap: float = Vector2(next.x - block.x, next.z - block.z).length()
		if gap < block.y and gap < Vector2(from.x - block.x, from.z - block.z).length():
			return false
	return true


## On sort de la riviere par n'importe quelle berge.
static func climbs(here: float, ahead: float, length: float) -> bool:
	return (ahead - here) / length < Hill.STEEPEST_WALK or here < 0.9 and ahead < 1.3


func hold(kind: int, left: int) -> void:
	if kind == _held_kind:
		return
	_held_kind = kind
	if _held != null:
		_held.free()
		_held = null
	if kind >= 0 and left > 0:
		_held = PieceView.sample(kind)
		_held.position = Vector3(0.0, 0.92, 0.48)
		_held.scale = Vector3.ONE * (0.55 if kind == Piece.Kind.WHEEL else 0.72)
		add_child(_held)


func face(way: Vector3) -> void:
	_facing = atan2(way.x, way.z)


func _limb(joint: Vector3, length: float, radius: float, color: Color) -> Node3D:
	var limb: Node3D = Node3D.new()
	limb.position = joint
	add_child(limb)
	Craft.tube(limb, Vector3.ZERO, Vector3.DOWN * length, radius, color)
	Craft.ball(limb, radius * 1.25, Vector3(0.0, -length, 0.03), Color("5a3f2c") if joint.y < 1.0 else Color("e8b48d"))
	return limb
