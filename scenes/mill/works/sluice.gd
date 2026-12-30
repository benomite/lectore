class_name Sluice
extends Node3D

const SHUTTER_LIFT: float = 0.95
const TURNS: float = 3.0
const FRAME_HEIGHT: float = 1.25
const CRANK_AT: Vector3 = Vector3(0.0, 0.85, 0.16)

var opening: Callable
var width: float

var _shutter: MeshInstance3D
var _crank: Node3D


func _init(how_open: Callable, wide: float) -> void:
	opening = how_open
	width = wide


func _ready() -> void:
	var frame: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.5, 0.5]:
		frame.board(Vector3(0.16, FRAME_HEIGHT, 0.18), Vector3(side * width, FRAME_HEIGHT * 0.5, 0.0))
	frame.board(Vector3(width + 0.4, 0.18, 0.24), Vector3(0.0, FRAME_HEIGHT, 0.0))
	frame.board(Vector3(width, 0.12, 0.16), Vector3(0.0, 0.85, 0.0))
	frame.pole(Vector3(0.0, 0.85, -0.1), Vector3(0.0, 0.85, 0.2), 0.1)
	add_child(frame.built("Frame"))
	_shutter = Joinery.of(Joinery.WOOD, Joinery.OAK).board(Vector3(width - 0.12, 1.5, 0.07), Vector3(0.0, -0.75, 0.0)) \
			.beam(Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 0.09).built("Shutter")
	add_child(_shutter)
	_crank = crank()
	_crank.position = CRANK_AT
	add_child(_crank)
	_crank.visible = false


func _process(_delta: float) -> void:
	var open: float = opening.call()
	_shutter.position.y = open * SHUTTER_LIFT
	_crank.rotation.z = -open * TURNS * TAU


func fit_the_crank(fitted: bool) -> void:
	_crank.visible = fitted


static func crank() -> Node3D:
	var handle: Node3D = Node3D.new()
	handle.name = "Crank"
	handle.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).pole(Vector3(0.0, 0.0, -0.06), Vector3(0.0, 0.0, 0.12), 0.045).beam(Vector3(0.0, 0.0, 0.1), Vector3(0.36, 0.0, 0.1), 0.05).built("Iron"))
	handle.add_child(Joinery.of(Joinery.WOOD, Color(0.95, 0.45, 0.35)).pole(Vector3(0.36, 0.0, 0.08), Vector3(0.36, 0.0, 0.34), 0.045).built("Grip"))
	return handle
