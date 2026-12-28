class_name WindFlag
extends Node3D

const POLE_HEIGHT: float = 1.4
const CLOTH_SIZE: Vector2 = Vector2(0.8, 0.5)
const WAVE_RATE: float = 2.2
const WAVE_ANGLE: float = 0.45
const POLE_COLOR: Color = Color("#8A6A4F")

@export var cloth_color: Color = Color("#D9826B")
@export var auto_advance: bool = true

var time: float = 0.0
var cloth: Node3D


func _ready() -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	pole.name = "Pole"
	var stick: CylinderMesh = CylinderMesh.new()
	stick.top_radius = 0.03
	stick.bottom_radius = 0.04
	stick.height = POLE_HEIGHT
	stick.material = FlatPaint.of(POLE_COLOR)
	pole.mesh = stick
	pole.position.y = POLE_HEIGHT * 0.5
	add_child(pole)
	cloth = Node3D.new()
	cloth.name = "Cloth"
	cloth.position.y = POLE_HEIGHT - CLOTH_SIZE.y * 0.5
	add_child(cloth)
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var plate: BoxMesh = BoxMesh.new()
	plate.size = Vector3(CLOTH_SIZE.x, CLOTH_SIZE.y, 0.02)
	plate.material = FlatPaint.of(cloth_color)
	sheet.mesh = plate
	sheet.position.x = CLOTH_SIZE.x * 0.5
	cloth.add_child(sheet)
	_wave()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	time += seconds
	_wave()


func _wave() -> void:
	cloth.rotation.y = sin(time * WAVE_RATE) * WAVE_ANGLE
