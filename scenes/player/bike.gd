class_name Bike
extends Node3D
## Le vélo du facteur (#306), peint comme le reste du village : des volumes simples en faces peintes
## (PaintedFace), jamais un aplat. Il avance vers +z ; `face` le tourne vers la direction de marche
## vue par la caméra guidée, `roll` fait tourner ses roues.

const WHEEL_RADIUS: float = 0.34
const WHEEL_TUBE: float = 0.05
const WHEELBASE: float = 1.0
const FRAME_COLOR: Color = Palette.TERRACOTTA
const WHEEL_COLOR: Color = Palette.SEPIA
const BELL_COLOR: Color = Palette.OCHRE

var _wheels: Array[MeshInstance3D] = []


func _ready() -> void:
	name = "Bike"
	for z: float in [-WHEELBASE / 2.0, WHEELBASE / 2.0]:
		_wheels.append(_add_wheel(z))
	_add_bar("Frame", Vector3(0.07, 0.07, WHEELBASE * 0.8), Vector3(0, WHEEL_RADIUS + 0.2, 0), FRAME_COLOR)
	_add_bar("Fork", Vector3(0.07, 0.5, 0.07), Vector3(0, WHEEL_RADIUS + 0.22, WHEELBASE / 2.0), FRAME_COLOR)
	_add_bar("Saddle", Vector3(0.18, 0.06, 0.3), Vector3(0, WHEEL_RADIUS + 0.5, -WHEELBASE * 0.3), WHEEL_COLOR)
	_add_bar("Handlebar", Vector3(0.5, 0.05, 0.05), Vector3(0, WHEEL_RADIUS + 0.5, WHEELBASE / 2.0), WHEEL_COLOR)
	_add_bar("Bell", Vector3(0.1, 0.09, 0.1), Vector3(0.14, WHEEL_RADIUS + 0.57, WHEELBASE / 2.0), BELL_COLOR)


## Tourne le vélo vers `direction` (au sol) ; sans mouvement, il garde sa direction.
func face(direction: Vector3) -> void:
	if Vector2(direction.x, direction.z).length_squared() > 0.0001:
		rotation.y = atan2(direction.x, direction.z)


## Les roues tournent de la distance parcourue.
func roll(distance: float) -> void:
	for wheel: MeshInstance3D in _wheels:
		wheel.rotate_x(distance / WHEEL_RADIUS)


func wheel_count() -> int:
	return _wheels.size()


func _add_wheel(z: float) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = WHEEL_RADIUS - WHEEL_TUBE
	mesh.outer_radius = WHEEL_RADIUS + WHEEL_TUBE
	mesh.rings = 24
	mesh.ring_segments = 8
	var wheel := MeshInstance3D.new()
	wheel.name = "Wheel%d" % _wheels.size()
	wheel.mesh = mesh
	wheel.rotation.z = PI / 2.0
	wheel.position = Vector3(0, WHEEL_RADIUS, z)
	wheel.set_surface_override_material(0, _material(WHEEL_COLOR))
	add_child(wheel)
	return wheel


func _add_bar(bar_name: String, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var bar := MeshInstance3D.new()
	bar.name = bar_name
	bar.mesh = mesh
	bar.position = at
	bar.set_surface_override_material(0, _material(color))
	add_child(bar)


func _material(tint: Color) -> ShaderMaterial:
	var material: ShaderMaterial = PaintedFace.material(PaintedFace.WALL)
	material.set_shader_parameter(&"tint", tint)
	return material
