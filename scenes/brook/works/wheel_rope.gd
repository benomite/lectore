class_name WheelRope
extends Node3D

const LONGEST: float = 6.6
const PIECES: int = 14
const THICK: float = 0.024
const SAG: float = 0.16
const HEMP: Color = Color(0.9, 0.78, 0.55)
const LYING: float = 0.03

var wheel: OldWheel
var hooks: Array[RopeHook] = []
var hooked_to: RopeHook

var _held_at: Callable
var _lies_at: Vector3
var _shortest: float = 0.0
var _strands: Array[MeshInstance3D] = []
var _end: MeshInstance3D
var _ground: MovingGround


static func from_the(turning: OldWheel, moving: MovingGround) -> WheelRope:
	var rope: WheelRope = WheelRope.new()
	rope.name = "WheelRope"
	rope.wheel = turning
	rope._ground = moving
	return rope


func _ready() -> void:
	var made: MeshInstance3D = Joinery.of(Joinery.PLASTER, HEMP).pole(Vector3.DOWN * 0.5, Vector3.UP * 0.5, THICK).built("Strand")
	for i: int in PIECES * 2:
		var strand: MeshInstance3D = MeshInstance3D.new()
		strand.mesh = made.mesh
		add_child(strand)
		_strands.append(strand)
	made.free()
	_end = Joinery.of(Joinery.PLASTER, Joinery.IRON).pole(Vector3(0.0, -0.07, 0.0), Vector3(0.0, 0.07, 0.0), 0.05).pole(Vector3(-0.09, -0.07, 0.0), Vector3(0.0, -0.07, 0.0), 0.022).pole(Vector3(-0.09, -0.07, 0.0), Vector3(-0.09, 0.03, 0.0), 0.02).built("Hook")
	add_child(_end)
	lay_down(BrookPlan.spot("rope"))


func end() -> Vector3:
	if hooked_to != null:
		return hooked_to.ring.call()
	return _held_at.call() if _held_at.is_valid() else _lies_at


func reaches(where: Vector3) -> bool:
	return wheel.pin().distance_to(where) < LONGEST


func take(hand: Callable) -> void:
	_let_go_of_the_hook()
	_held_at = hand


func lay_down(spot: Vector2) -> void:
	_let_go_of_the_hook()
	_held_at = Callable()
	_lies_at = Vector3(spot.x, _ground.height_at(spot) + LYING * 2.0, spot.y)


func hook_to(hook: RopeHook) -> void:
	_held_at = Callable()
	hooked_to = hook
	hook.is_roped = true
	_shortest = INF
	for i: int in 24:
		_shortest = minf(_shortest, wheel.pin_at(TAU * i / 24.0).distance_to(hook.runs_over))


func offers_to(hand: BrookHand, ahead: Vector2) -> Array[AtHand]:
	var found: Array[AtHand] = []
	if hand.rope == self:
		for hook: RopeHook in hooks:
			found.append(AtHand.of(hook.get_parent() as Node3D, hook.stands_at.distance_to(ahead) * 0.6, hand.hook_the_rope_to.bind(hook)))
	elif hand.is_free():
		var where: Vector2 = hooked_to.stands_at if hooked_to != null else AtHand.flat(end())
		found.append(AtHand.of(_end, where.distance_to(ahead) * BrookHand.EASY_TO_FIND, hand.take_the_rope.bind(self)))
	return found


func _process(_delta: float) -> void:
	_end.global_position = end()
	var from: Vector3 = wheel.pin()
	if hooked_to == null:
		_hang(0, from, end(), SAG * 2.0)
		_hang(PIECES, end(), end(), 0.0)
		return
	hooked_to.pull.call(from.distance_to(hooked_to.runs_over) - _shortest)
	_hang(0, from, hooked_to.runs_over, SAG * 0.3)
	_hang(PIECES, hooked_to.runs_over, end(), 0.0)


func _let_go_of_the_hook() -> void:
	if hooked_to != null:
		hooked_to.pull.call(0.0)
		hooked_to.is_roped = false
	hooked_to = null


func _hang(first: int, from: Vector3, to: Vector3, sag: float) -> void:
	for i: int in PIECES:
		_lay(_strands[first + i], _hanging(from, to, float(i) / PIECES, sag), _hanging(from, to, float(i + 1) / PIECES, sag))


func _hanging(from: Vector3, to: Vector3, share: float, sag: float) -> Vector3:
	var at: Vector3 = from.lerp(to, share) + Vector3.DOWN * sag * from.distance_to(to) * 4.0 * share * (1.0 - share)
	at.y = maxf(at.y, _ground.height_at(AtHand.flat(at)) + LYING)
	return at


static func _lay(strand: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	strand.visible = along.length() > 0.001
	if strand.visible:
		var up: Vector3 = along.normalized()
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		strand.transform = Transform3D(Basis(side, along, side.cross(up)), (from + to) * 0.5)
