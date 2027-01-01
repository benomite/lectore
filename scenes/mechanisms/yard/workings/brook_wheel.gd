class_name BrookWheel
extends Node3D

const AXLE_END: float = 1.5

var machine: Machine

var _flow: MillWorks = MillWorks.new()
var _end: Node3D = Node3D.new()


static func driving(built: Machine) -> BrookWheel:
	var wheel: BrookWheel = BrookWheel.new()
	wheel.name = "BrookWheel"
	wheel.machine = built
	return wheel


func _ready() -> void:
	_flow.pond_level = MillWorks.POND_FULL
	_flow.big_gate = 1.0
	var painted: WaterWheel = WaterWheel.new(_flow)
	painted.rotation.y = PI
	add_child(painted)
	_end.position.y = MachinePart.AXLE_HEIGHT
	_end.add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).pole(Vector3(AXLE_END - 0.3, 0.0, 0.0), Vector3(AXLE_END, 0.0, 0.0), 0.17).board(Vector3(0.05, 0.34, 0.1), Vector3(AXLE_END - 0.02, 0.0, 0.0)).built("AxleEnd"))
	add_child(_end)
	var bearing: MeshInstance3D = PartShapes.trestle(MachinePart.PULLEY)
	bearing.position = Vector3(AXLE_END - 0.3, MachinePart.AXLE_HEIGHT - 0.12, 0.0)
	add_child(bearing)
	Solids.furniture(self, [Solids.box(Vector3(1.3, 2.9, 3.6))])


func _process(_delta: float) -> void:
	_end.rotation.x = machine.wheel.angle
	_flow.wheel_angle = machine.wheel.angle
	_flow.wheel_speed = MillWorks.FULL_SPEED * machine.speed / Machine.WHEEL_SPEED
	_flow.brake_on = machine.is_blocked()
