class_name FreeCamera
extends Camera3D

const LOOK_HEIGHT: float = 1.35
const LOWEST: float = -0.12
const HIGHEST: float = 1.25
const MOUSE_TURN: float = 0.0032
const STICK_TURN: float = 2.6
const STICK_DEAD: float = 0.16
const FOLLOWS_THE_WALK: float = 0.55
const SECONDS_BEFORE_FOLLOWING: float = 1.4
const SMOOTH: float = 9.0
const COMES_BACK: float = 2.2
const NEAREST: float = 0.9
const ABOVE_THE_GROUND: float = 0.35
const EYE_ROOM: float = 0.22
const FROM_AFAR: Dictionary = {"distance": 12.5, "fov": 46.0, "tilt": 0.17}
const WALKING: Dictionary = {"distance": 5.6, "fov": 50.0, "tilt": 0.2}
const CONTEMPLATING: Dictionary = {"distance": 8.5, "fov": 46.0}
const UNDER_BRANCHES: Dictionary = {"distance": 2.7, "fov": 58.0}
const INDOORS: Dictionary = {"distance": 5.2, "fov": 46.0, "tilt": 0.42}
const ON_THE_STAIRS: Dictionary = {"distance": 3.6, "fov": 54.0, "tilt": 0.12}
const LOOKS_AGAIN_IN: float = 1.0

var target: Node3D
var surface_at: Callable = MillRelief.walk_height_at
var yaw: float = 0.0
var pitch: float = 0.24
var framing: Dictionary = WALKING
var is_held: bool = false

var _focus: Vector3
var _distance: float = 5.6
var _farther: float = 0.0
var _since_turned: float = 10.0


func look_from(heading: float, tilt: float) -> void:
	yaw = heading
	pitch = clampf(tilt, LOWEST, HIGHEST)


func arrive() -> void:
	_focus = _wanted_focus()
	_distance = framing["distance"] + _farther
	fov = framing["fov"]
	_place(1.0)


func draw_near(seconds: float) -> void:
	_farther = maxf(0.0, _distance - WALKING["distance"])
	framing = WALKING
	create_tween().tween_property(self, "_farther", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func settle_behind(heading: float, tilt: float, distance: float, seconds: float) -> Tween:
	var from: Vector3 = Vector3(yaw, pitch, _distance)
	return _ease(seconds, func(share: float) -> void:
		yaw = lerp_angle(from.x, heading, share)
		pitch = lerpf(from.y, tilt, share)
		_distance = lerpf(from.z, distance, share)
		_focus = _focus.lerp(_wanted_focus(), share)
		global_transform = _behind_the_focus(_distance))


func glide_to(eye: Vector3, way: Vector3, seconds: float) -> Tween:
	var from: Transform3D = global_transform
	var there: Transform3D = Transform3D(Basis.looking_at(way, Vector3.UP), eye)
	return _ease(seconds, func(share: float) -> void: global_transform = from.interpolate_with(there, share))


func look_again_at_the_walker(heading: float) -> void:
	var from: Transform3D = global_transform
	look_from(heading, framing["tilt"])
	await _ease(LOOKS_AGAIN_IN, func(share: float) -> void:
		_focus = _wanted_focus()
		_distance = _free_length(_way_back(), framing["distance"])
		global_transform = from.interpolate_with(_behind_the_focus(_distance), share)).finished
	is_held = false


func _ease(seconds: float, moving: Callable) -> Tween:
	var move: Tween = create_tween()
	move.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	move.tween_method(moving, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return move


func _way_back() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))


func _behind_the_focus(distance: float) -> Transform3D:
	var back: Vector3 = _way_back()
	return Transform3D(Basis.looking_at(-back, Vector3.UP), _focus + back * distance)


func turn(by: Vector2) -> void:
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch + by.y, LOWEST, HIGHEST)
	if by.length() > 0.0005:
		_since_turned = 0.0


func turn_with_the_mouse(motion: Vector2) -> void:
	turn(motion * MOUSE_TURN)


func _physics_process(delta: float) -> void:
	if target == null or is_held:
		return
	_since_turned += delta
	turn(_stick() * STICK_TURN * delta)
	if _since_turned > SECONDS_BEFORE_FOLLOWING:
		yaw = wrapf(yaw - Postman.input_vector().x * FOLLOWS_THE_WALK * delta, -PI, PI)
	_focus = _focus.lerp(_wanted_focus(), 1.0 - exp(-SMOOTH * delta))
	fov = lerpf(fov, framing["fov"], 1.0 - exp(-COMES_BACK * delta))
	_place(1.0 - exp(-COMES_BACK * delta))


func _wanted_focus() -> Vector3:
	return target.global_position + Vector3.UP * LOOK_HEIGHT


func _place(share: float) -> void:
	var back: Vector3 = _way_back()
	var free: float = _free_length(back, framing["distance"] + _farther)
	_distance = free if free < _distance else lerpf(_distance, free, share)
	var eye: Vector3 = _focus + back * _distance
	eye.y = maxf(eye.y, surface_at.call(Vector2(eye.x, eye.z)) + ABOVE_THE_GROUND)
	global_transform = Transform3D(Basis.looking_at(_focus - eye, Vector3.UP), eye)


func _free_length(back: Vector3, wanted: float) -> float:
	return maxf(NEAREST, minf(_length_before_a_wall(back, wanted), _length_before_the_leaves(back, wanted)))


func _length_before_a_wall(back: Vector3, wanted: float) -> float:
	var eye: SphereShape3D = SphereShape3D.new()
	eye.radius = EYE_ROOM
	var path: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	path.shape = eye
	path.transform.origin = _focus
	path.motion = back * wanted
	path.collision_mask = Solids.WALLS
	return wanted * get_world_3d().direct_space_state.cast_motion(path)[0]


func _length_before_the_leaves(back: Vector3, wanted: float) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_focus, _focus + back * (wanted + EYE_ROOM), Solids.FOLIAGE)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return wanted if hit.is_empty() else _focus.distance_to(hit["position"]) - EYE_ROOM


static func _stick() -> Vector2:
	var tilt: Vector2 = Vector2.ZERO
	for pad: int in Input.get_connected_joypads():
		tilt += Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	return tilt if tilt.length() > STICK_DEAD else Vector2.ZERO
