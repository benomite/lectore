class_name OldWheel
extends Node3D

signal pushed

const SITS_ABOVE_THE_BED: float = 1.06
const PUSHED_BY: float = 1.6
const FASTEST: float = 1.5
const GETS_GOING: float = 0.35
const BARELY: float = 0.03
const PUSHED_BY_HAND: float = 0.7
const HALF_WIDE: float = 2.0
const CRANK_AT: Vector3 = Vector3(-1.66, WaterWheel.AXLE_HEIGHT, 0.0)
const PIN: Vector3 = Vector3(-0.16, 0.42, 0.0)
const FOOT: float = -2.0

var ground: MovingGround
var speed: float = 0.0
var angle: float = 0.0

var _flow: MillWorks = MillWorks.new()
var _crank: Node3D = Node3D.new()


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
	_crank.position = CRANK_AT
	_crank.add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).pole(Vector3(-0.06, 0.0, 0.0), Vector3(0.16, 0.0, 0.0), 0.15).board(Vector3(0.09, 0.56, 0.13), Vector3(0.0, 0.2, 0.0)).pole(Vector3(-0.22, PIN.y, 0.0), Vector3(0.0, PIN.y, 0.0), 0.035).built("Crank"))
	add_child(_crank)
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.32, 0.32]:
		wood.beam(Vector3(-1.25, FOOT, side), Vector3(-1.25, WaterWheel.AXLE_HEIGHT - 0.1, side * 0.3), 0.11)
	wood.beam(Vector3(-1.25, WaterWheel.AXLE_HEIGHT - 0.2, -0.28), Vector3(-1.25, WaterWheel.AXLE_HEIGHT - 0.2, 0.28), 0.1)
	add_child(wood.built("Trestle"))
	Solids.furniture(self, [Solids.box(Vector3(1.3, 3.4, 3.4)), _post_at(-1.25, 0.0)])


func pin() -> Vector3:
	return pin_at(angle)


func pin_at(turned: float) -> Vector3:
	return to_global(CRANK_AT + Basis(Vector3.RIGHT, -turned) * PIN)


func offers_to(hand: BrookHand, ahead: Vector2) -> Array[AtHand]:
	if not hand.is_free():
		return []
	return [AtHand.of(self, AtHand.flat(global_position).distance_to(ahead) - HALF_WIDE + BrookHand.WITHIN_REACH * 0.5, hand.reach_out_to.bind(global_position, _take_a_push))]


func _take_a_push() -> void:
	speed = minf(FASTEST, speed + PUSHED_BY_HAND)
	pushed.emit()


func _process(delta: float) -> void:
	speed = move_toward(speed, _push_of_the_water(), GETS_GOING * delta)
	angle = fposmod(angle + speed * delta, TAU)
	_flow.wheel_angle = angle
	_flow.wheel_speed = MillWorks.FULL_SPEED * speed / FASTEST
	_crank.rotation.x = -angle


func _push_of_the_water() -> float:
	var spot: Vector2 = Vector2(position.x, position.z)
	var push: float = 0.0
	for along: float in [-0.3, 0.0, 0.3]:
		var under: Vector2 = spot + Vector2(0.0, along)
		push += ground.current_at(under).y * minf(ground.depth_at(under) * 8.0, 1.0) / 3.0
	return clampf(push * PUSHED_BY, 0.0, FASTEST) if push > BARELY else 0.0


func _post_at(across: float, along: float) -> CollisionShape3D:
	var post: CollisionShape3D = Solids.post(0.14)
	post.position += Vector3(across, 0.0, along)
	return post
