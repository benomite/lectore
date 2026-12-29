class_name SplashDroplets
extends Node3D

signal finished

const COUNT: int = 8
const SECONDS: float = 0.9
const OUTWARD_SPEED: float = 1.4
const UP_SPEED: float = 3.0
const GRAVITY: float = 9.0
const DROPLET_RADIUS: float = 0.07
const WATER_BLUE: Color = Color("#A9CCE8")

@export var auto_advance: bool = true

var color: Color = WATER_BLUE
var jumps: bool = true

var droplets: Array[MeshInstance3D] = []

var _age: float = SECONDS


func _ready() -> void:
	for i: int in COUNT:
		var drop: MeshInstance3D = MeshInstance3D.new()
		drop.name = "Droplet%d" % i
		var bead: SphereMesh = SphereMesh.new()
		bead.radius = DROPLET_RADIUS
		bead.height = DROPLET_RADIUS * 2.0
		bead.material = FlatPaint.of(color)
		drop.mesh = bead
		add_child(drop)
		droplets.append(drop)
	_place()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	var was_splashing: bool = is_splashing()
	_age = minf(SECONDS, _age + seconds)
	_place()
	if was_splashing and not is_splashing():
		finished.emit()


func splash() -> void:
	_age = 0.0
	_place()


func is_splashing() -> bool:
	return _age < SECONDS


func _place() -> void:
	var leap: float = UP_SPEED if jumps else 0.0
	for i: int in droplets.size():
		var heading: float = TAU * float(i) / COUNT
		var drop: MeshInstance3D = droplets[i]
		drop.visible = is_splashing()
		drop.position = Vector3(cos(heading) * OUTWARD_SPEED * _age, leap * _age - 0.5 * GRAVITY * _age * _age, sin(heading) * OUTWARD_SPEED * _age)
