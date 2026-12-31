class_name RedRibbon
extends Node3D

const RED: Color = Color(1.0, 0.26, 0.24)
const TAILS: Array[Vector3] = [Vector3(-0.09, -0.3, 0.02), Vector3(0.08, -0.36, 0.02)]
const LOOPS: Array[Vector3] = [Vector3(-0.17, 0.05, 0.03), Vector3(0.17, 0.06, 0.03)]
const FLUTTER: float = 0.22

var _tails: Array[Node3D] = []
var _time: float = 0.0


func _ready() -> void:
	name = "RedRibbon"
	var bow: Joinery = _cloth().board(Vector3(0.07, 0.07, 0.05), Vector3.ZERO)
	for loop: Vector3 in LOOPS:
		bow.beam(Vector3.ZERO, loop + Vector3.UP * 0.05, 0.035).beam(loop + Vector3.UP * 0.05, loop + Vector3.DOWN * 0.04, 0.035).beam(loop + Vector3.DOWN * 0.04, Vector3.ZERO, 0.035)
	add_child(bow.built("Bow"))
	for tail: Vector3 in TAILS:
		var hanging: Node3D = Node3D.new()
		hanging.add_child(_cloth().board(Vector3(0.055, tail.length(), 0.012), tail * 0.5, Vector3(0.0, 0.0, atan2(tail.x, -tail.y))).built("Tail"))
		add_child(hanging)
		_tails.append(hanging)


func _process(delta: float) -> void:
	_time += delta
	for i: int in _tails.size():
		_tails[i].rotation = Vector3(-0.12 + sin(_time * 1.7 + i) * FLUTTER * 0.5, 0.0, sin(_time * 1.1 + i * 2.0) * FLUTTER)


static func _cloth() -> Joinery:
	return Joinery.of(Joinery.PLASTER, RED)
