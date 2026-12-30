class_name Bike
extends Node3D

const WHEEL_RADIUS: float = 0.34
const TYRE: float = 0.028
const SPOKES: int = 10
const SPOKE: float = 0.006
const TUBE: float = 0.022
const TUBE_SIDES: int = 10
const REAR_HUB: Vector3 = Vector3(0.0, WHEEL_RADIUS, -0.5)
const FRONT_HUB: Vector3 = Vector3(0.0, WHEEL_RADIUS, 0.55)
const PEDALS: Vector3 = Vector3(0.0, 0.3, -0.06)
const UNDER_THE_SADDLE: Vector3 = Vector3(0.0, 0.76, -0.24)
const STEERING_FOOT: Vector3 = Vector3(0.0, 0.66, 0.4)
const STEERING_HEAD: Vector3 = Vector3(0.0, 0.94, 0.33)
const GRIP: Vector3 = Vector3(0.24, 1.0, 0.16)
const RACK_HEIGHT: float = 0.76
const RACK_FROM: float = -0.34
const RACK_TO: float = -0.8
const RACK_HALF_WIDTH: float = 0.11
const FRAME_COLOR: Color = Palette.TERRACOTTA
const TYRE_COLOR: Color = Palette.SEPIA
const LEATHER: Color = Color(0.72, 0.5, 0.34)
const METAL: Color = Color(0.82, 0.82, 0.78)
const BELL_COLOR: Color = Palette.OCHRE

var _wheels: Array[Node3D] = []


func _ready() -> void:
	name = "Bike"
	_build_the_wheels()
	_build_the_frame()
	_build_the_handlebar()
	_build_the_saddle()
	_build_the_rack()


func roll(distance: float) -> void:
	for wheel: Node3D in _wheels:
		wheel.rotate_x(distance / WHEEL_RADIUS)


func wheel_count() -> int:
	return _wheels.size()


func _build_the_wheels() -> void:
	for hub: Vector3 in [REAR_HUB, FRONT_HUB]:
		var wheel := Node3D.new()
		wheel.name = "Wheel%d" % _wheels.size()
		wheel.position = hub
		add_child(wheel)
		_wheels.append(wheel)
		_add(wheel, "Tyre", _tyre(), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), TYRE_COLOR)
		for spoke: int in SPOKES:
			var rim: Vector3 = Vector3.UP.rotated(Vector3.RIGHT, TAU * spoke / SPOKES) * (WHEEL_RADIUS - TYRE)
			_add_tube(wheel, "Spoke", Vector3.ZERO, rim, SPOKE, METAL)


func _build_the_frame() -> void:
	for tube: Array in [
		[STEERING_FOOT, PEDALS], [STEERING_HEAD, UNDER_THE_SADDLE], [PEDALS, UNDER_THE_SADDLE],
		[PEDALS, REAR_HUB], [UNDER_THE_SADDLE, REAR_HUB], [STEERING_FOOT, STEERING_HEAD], [STEERING_FOOT, FRONT_HUB],
	]:
		_add_tube(self, "Frame", tube[0], tube[1], TUBE, FRAME_COLOR)


func _build_the_handlebar() -> void:
	_add_tube(self, "Stem", STEERING_HEAD, STEERING_HEAD + Vector3.UP * 0.08, TUBE * 0.8, METAL)
	for side: float in [-1.0, 1.0]:
		var elbow: Vector3 = Vector3(GRIP.x * side, GRIP.y + 0.02, STEERING_HEAD.z)
		_add_tube(self, "Handlebar", STEERING_HEAD + Vector3.UP * 0.08, elbow, TUBE * 0.7, METAL)
		_add_tube(self, "Grip", elbow, Vector3(GRIP.x * side, GRIP.y, GRIP.z), TUBE, LEATHER)
	_add(self, "Bell", _ball(0.045), Transform3D(Basis.IDENTITY, Vector3(0.1, GRIP.y + 0.05, STEERING_HEAD.z)), BELL_COLOR)


func _build_the_saddle() -> void:
	_add(self, "Saddle", _ball(0.1), Transform3D(Basis.from_scale(Vector3(0.95, 0.4, 1.5)), UNDER_THE_SADDLE + Vector3.UP * 0.04), LEATHER)


func _build_the_rack() -> void:
	for side: float in [-1.0, 0.0, 1.0]:
		var across: Vector3 = Vector3.RIGHT * RACK_HALF_WIDTH * side
		_add_tube(self, "Rack", across + Vector3(0.0, RACK_HEIGHT, RACK_FROM), across + Vector3(0.0, RACK_HEIGHT, RACK_TO), TUBE * 0.55, METAL)
	for end: float in [RACK_FROM, RACK_TO]:
		_add_tube(self, "Rack", Vector3(-RACK_HALF_WIDTH, RACK_HEIGHT, end), Vector3(RACK_HALF_WIDTH, RACK_HEIGHT, end), TUBE * 0.55, METAL)
	for side: float in [-1.0, 1.0]:
		_add_tube(self, "Stay", REAR_HUB + Vector3.RIGHT * 0.05 * side, Vector3(RACK_HALF_WIDTH * side, RACK_HEIGHT, RACK_TO + 0.12), TUBE * 0.5, METAL)


func _add_tube(holder: Node3D, tube_name: String, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = from.distance_to(to)
	tube.radial_segments = TUBE_SIDES
	tube.rings = 1
	_add(holder, tube_name, tube, Transform3D(Basis(Quaternion(Vector3.UP, from.direction_to(to))), (from + to) * 0.5), color)


func _add(holder: Node3D, part_name: String, mesh: Mesh, at: Transform3D, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.transform = at
	part.set_surface_override_material(0, NoticeBoard.paint(color))
	holder.add_child(part, true)


static func _tyre() -> TorusMesh:
	var tyre := TorusMesh.new()
	tyre.inner_radius = WHEEL_RADIUS - TYRE
	tyre.outer_radius = WHEEL_RADIUS + TYRE
	tyre.rings = 36
	tyre.ring_segments = 10
	return tyre


static func _ball(radius: float) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	return ball
