class_name FrontDoor
extends Node3D

const OPENING: Vector2 = Vector2(0.84, 1.57)
const SILL: Vector3 = Vector3(-4.41, 0.37, -1.16)
const DOORWAY_FORWARD: float = 0.0
const BEHIND_THE_JAMBS: float = 0.16
const DOORWAY_INSIDE: float = 0.03
const LEAF_DEPTH: float = 0.21
const HOUSE_LAYER: int = 10
const CLEAR_OF_THE_WALL: float = 0.3
const STEPS: Array[Vector2] = [Vector2(-0.55, 0.37), Vector2(-0.27, 0.2)]
const STEPS_HALF_WIDTH: float = 0.72
const PORCH_HALF_WIDTH: float = 0.5
const WIDE_OPEN: float = 1.75
const SECONDS_TO_OPEN: float = 0.9
const BEHIND_THE_WALKER: Dictionary = {"inward": 2.3, "outward": 1.35}
const EYE_LEVEL_TILT: float = 0.1
const SECONDS_TO_TURN: float = 0.65
const SECONDS_TO_FOLLOW: float = 1.4
const WALKS_IN: float = 1.75
const STROLL: float = 0.5
const EYE_IN_THE_DOORWAY: float = 1.12
const FILLS_THE_VIEW: float = 0.12

signal crossed

var indoors: MillIndoors
var postman: Postman
var camera: FreeCamera

var _from_outside: Doorway
var _from_inside: Doorway
var _leaf: Node3D
var _is_crossing: bool = false


static func to_the_kitchen() -> Vector3:
	return MillIndoors.KITCHEN_AT + MillKitchen.DOOR_SILL - SILL


static func step_at(spot: Vector2) -> float:
	if absf(spot.x - SILL.x) > STEPS_HALF_WIDTH or spot.y < SILL.z - 0.2:
		return 0.0
	for step: Vector2 in STEPS:
		if spot.y < step.x:
			return step.y
	return 0.0


func hang(house: Node3D) -> void:
	name = "FrontDoor"
	_from_outside = Doorway.through(OPENING + Vector2.ONE * BEHIND_THE_JAMBS, to_the_kitchen())
	_from_outside.position = SILL + Vector3(0.0, OPENING.y * 0.5, DOORWAY_FORWARD)
	add_child(_from_outside)
	_from_inside = Doorway.through(OPENING, -to_the_kitchen())
	_from_inside.position = SILL + to_the_kitchen() + Vector3(0.0, OPENING.y * 0.5, -DOORWAY_INSIDE)
	_from_inside.rotation.y = PI
	add_child(_from_inside)
	_from_inside.never_shows(HOUSE_LAYER)
	_leaf = Node3D.new()
	_leaf.name = "Leaf"
	_leaf.position = SILL + to_the_kitchen() + Vector3(-OPENING.x * 0.5, 0.0, 0.0)
	add_child(_leaf)
	var painted_side: MeshInstance3D = DoorLeaf.taken_out_of(house, Rect2(SILL.x - OPENING.x * 0.5, SILL.y, OPENING.x, OPENING.y), SILL.z, LEAF_DEPTH)
	painted_side.position += Vector3(-SILL.x + OPENING.x * 0.5, -SILL.y, -SILL.z)
	_leaf.add_child(painted_side)
	_leaf.add_child(DoorLeaf.back(OPENING))
	for painted: MeshInstance3D in KitModel.meshes(house):
		painted.layers = 1 << (HOUSE_LAYER - 1)


func is_pushed_by(walker: Vector3, way: Vector3) -> bool:
	var from_the_sill: Vector3 = walker - SILL
	if MillIndoors.is_indoors(Vector2(walker.x, walker.z)):
		from_the_sill -= to_the_kitchen()
		return absf(from_the_sill.x) < 0.45 and from_the_sill.z > -0.75 and way.z > 0.7
	return absf(from_the_sill.x) < 0.45 and from_the_sill.z < 0.75 and way.z < -0.7


func _process(_delta: float) -> void:
	var eye: Vector3 = camera.global_position
	var is_eye_indoors: bool = MillIndoors.is_indoors(Vector2(eye.x, eye.z))
	var from_the_sill: Vector3 = eye - SILL - (to_the_kitchen() if is_eye_indoors else Vector3.ZERO)
	_leaf.visible = not is_eye_indoors or from_the_sill.z < CLEAR_OF_THE_WALL
	camera.set_cull_mask_value(HOUSE_LAYER, is_eye_indoors or absf(from_the_sill.x) > PORCH_HALF_WIDTH or from_the_sill.z > CLEAR_OF_THE_WALL or from_the_sill.z < -1.0)
	if not _is_crossing:
		return
	for doorway: Doorway in [_from_outside, _from_inside]:
		if doorway.visible:
			doorway.look_through(camera)
	indoors.kitchen.stand_open_to(_from_outside.eye() if _from_outside.visible else camera.global_position)


func go_in() -> void:
	await _cross(_from_outside, _from_inside, Vector3.FORWARD, 0.0, "inward")


func go_out() -> void:
	await _cross(_from_inside, _from_outside, Vector3.BACK, PI, "outward")


func _cross(near: Doorway, far: Doorway, way: Vector3, heading: float, sense: String) -> void:
	_is_crossing = true
	camera.is_held = true
	postman.controlled = false
	postman.walk_direction = Vector3.ZERO
	postman.turn_to(near.global_position)
	near.open_up(true)
	await camera.settle_behind(heading, EYE_LEVEL_TILT, BEHIND_THE_WALKER[sense], SECONDS_TO_TURN).finished
	Sound.play_sfx(&"door")
	_swing_to(WIDE_OPEN)
	await get_tree().create_timer(SECONDS_TO_OPEN * 0.6).timeout
	var sill: Vector3 = near.global_position - Vector3.UP * OPENING.y * 0.5
	postman.stroll_to(sill, STROLL)
	await postman.arrived
	postman.pass_to(near.to_the_other_side)
	var beyond: Vector3 = sill + near.to_the_other_side
	postman.stroll_to(beyond + way * WALKS_IN, STROLL)
	var eye: Vector3 = sill + Vector3.UP * EYE_IN_THE_DOORWAY - way * FILLS_THE_VIEW
	await camera.glide_to(eye, way, SECONDS_TO_FOLLOW).finished
	camera.global_position += near.to_the_other_side
	near.open_up(false)
	far.open_up(false)
	crossed.emit()
	await camera.look_again_at_the_walker(heading)
	_swing_to(0.0)
	postman.controlled = true
	_is_crossing = false


func _swing_to(angle: float) -> void:
	create_tween().tween_property(_leaf, "rotation:y", angle, SECONDS_TO_OPEN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
