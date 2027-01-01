class_name OldWheel
extends Node3D

signal struck

const SITS_ABOVE_THE_BED: float = 1.06
const PUSHED_BY: float = 1.6
const FASTEST: float = 1.5
const GETS_GOING: float = 0.35
const BARELY: float = 0.03
const AXLE_END: float = -1.5
const BELL_AT: Vector3 = Vector3(-1.9, 2.55, 0.0)
const FOOT: float = -2.0
const LEVER_LIFTS: float = 0.5
const BRONZE: Color = Color(0.93, 0.72, 0.36)

var ground: MovingGround
var speed: float = 0.0
var angle: float = 0.0

var _flow: MillWorks = MillWorks.new()
var _cam: Node3D = Node3D.new()
var _bell: Node3D = Node3D.new()
var _lift_before: float = 0.0


static func in_the(moving: MovingGround) -> OldWheel:
	var wheel: OldWheel = OldWheel.new()
	wheel.name = "OldWheel"
	wheel.ground = moving
	var spot: Vector2 = BrookPlan.spot("wheel")
	wheel.position = Vector3(spot.x, moving.height_at(spot) + SITS_ABOVE_THE_BED, spot.y)
	return wheel


func _ready() -> void:
	_flow.brake_on = false
	add_child(WaterWheel.new(_flow))
	_cam.position = Vector3(AXLE_END - 0.12, WaterWheel.AXLE_HEIGHT, 0.0)
	_cam.add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).pole(Vector3(-0.08, 0.0, 0.0), Vector3(0.16, 0.0, 0.0), 0.17).board(Vector3(0.1, 0.42, 0.12), Vector3(0.0, 0.2, 0.0)).built("Cam"))
	add_child(_cam)
	_hang_the_bell()
	Solids.furniture(self, [Solids.box(Vector3(1.3, 3.4, 3.4)), _post_at(-1.25, 0.0), _post_at(-1.9, -0.7), _post_at(-1.9, 0.7)])


func _process(delta: float) -> void:
	speed = move_toward(speed, _push_of_the_water(), GETS_GOING * delta)
	angle = fposmod(angle + speed * delta, TAU)
	_flow.wheel_angle = angle
	_flow.wheel_speed = MillWorks.FULL_SPEED * speed / FASTEST
	_cam.rotation.x = -angle
	_swing_the_bell()


func _push_of_the_water() -> float:
	var spot: Vector2 = Vector2(position.x, position.z)
	var push: float = 0.0
	for along: float in [-0.3, 0.0, 0.3]:
		var under: Vector2 = spot + Vector2(0.0, along)
		push += ground.current_at(under).y * minf(ground.depth_at(under) * 8.0, 1.0) / 3.0
	return clampf(push * PUSHED_BY, 0.0, FASTEST) if push > BARELY else 0.0


func _swing_the_bell() -> void:
	var lift: float = smoothstep(0.55, 1.0, cos(angle))
	_bell.rotation.x = lift * LEVER_LIFTS
	if lift < 0.5 and _lift_before >= 0.5:
		struck.emit()
	_lift_before = lift


func _hang_the_bell() -> void:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.7, 0.7]:
		wood.beam(Vector3(BELL_AT.x, FOOT, side), Vector3(BELL_AT.x, BELL_AT.y + 0.12, side), 0.14)
	wood.beam(Vector3(BELL_AT.x, BELL_AT.y + 0.12, -0.9), Vector3(BELL_AT.x, BELL_AT.y + 0.12, 0.9), 0.15)
	for side: float in [-0.32, 0.32]:
		wood.beam(Vector3(-1.25, FOOT, side), Vector3(-1.25, WaterWheel.AXLE_HEIGHT - 0.1, side * 0.3), 0.11)
	wood.beam(Vector3(-1.25, WaterWheel.AXLE_HEIGHT - 0.2, -0.28), Vector3(-1.25, WaterWheel.AXLE_HEIGHT - 0.2, 0.28), 0.1)
	add_child(wood.built("Frame"))
	_bell.position = BELL_AT
	add_child(_bell)
	_bell.add_child(Joinery.of(Joinery.PLASTER, BRONZE).pole(Vector3(0.0, -0.6, 0.0), Vector3(0.0, -0.52, 0.0), 0.3, 0.26).pole(Vector3(0.0, -0.52, 0.0), Vector3(0.0, -0.24, 0.0), 0.26, 0.17) \
			.pole(Vector3(0.0, -0.24, 0.0), Vector3(0.0, -0.1, 0.0), 0.17, 0.08).pole(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.08, 0.0), 0.04).built("Bronze"))
	_bell.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).pole(Vector3(0.0, -0.7, 0.0), Vector3(0.0, -0.58, 0.0), 0.06).built("Clapper"))


func _post_at(across: float, along: float) -> CollisionShape3D:
	var post: CollisionShape3D = Solids.post(0.14)
	post.position += Vector3(across, 0.0, along)
	return post
