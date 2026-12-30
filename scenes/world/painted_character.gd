class_name PaintedCharacter
extends PaintedModel

const TURN_RATE: float = 12.0
const SETTLED_ANGLE: float = 0.005
const BLEND_SECONDS: float = 0.18
const BREATH: float = 0.012
const HOP_HEIGHT: float = 0.22
const HOP_SECONDS: float = 0.15
const WOBBLE_ANGLE: float = 0.12
const WOBBLE_SECONDS: float = 0.12
const TALK_RATE: float = 11.0
const TALK_NOD: float = 0.018
const TALK_SWAY: float = 0.022

var heading: Vector3 = Vector3.BACK
var pose: StringName = &""

var _clips: AnimationPlayer
var _head: HeadTurn
var _talk_clock: float = 0.0
var _talk_share: float = 0.0
var _gesture: Tween


static func named(scene: PackedScene, tall: float) -> PaintedCharacter:
	var character: PaintedCharacter = PaintedCharacter.new()
	character.model = scene
	character.height = tall
	return character


func _ready() -> void:
	super()
	_clips = figure.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _clips == null:
		_breathe_in_place()


func _process(delta: float) -> void:
	if absf(angle_difference(rotation.y, _heading_angle())) > SETTLED_ANGLE:
		rotation.y = lerp_angle(rotation.y, _heading_angle(), minf(1.0, TURN_RATE * delta))
	_nod_while_talking(delta)


func face(direction: Vector3) -> void:
	var ground: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if ground.length_squared() > 0.0001:
		heading = ground.normalized()


func face_at_once(direction: Vector3) -> void:
	face(direction)
	rotation.y = _heading_angle()


func hop() -> void:
	var gesture: Tween = _new_gesture()
	for bounce: int in 2:
		gesture.tween_property(figure, "position:y", HOP_HEIGHT, HOP_SECONDS).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		gesture.tween_property(figure, "position:y", -HOP_HEIGHT, HOP_SECONDS).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func wobble() -> void:
	var gesture: Tween = _new_gesture()
	for lean: float in [WOBBLE_ANGLE, -WOBBLE_ANGLE, WOBBLE_ANGLE * 0.5, 0.0]:
		gesture.tween_property(self, "rotation:z", lean, WOBBLE_SECONDS).set_trans(Tween.TRANS_SINE)


func is_moved() -> bool:
	return _gesture != null and _gesture.is_running()


func talk(delta: float) -> void:
	_talk_clock += delta
	_talk_share = 1.0


func _new_gesture() -> Tween:
	if is_moved():
		_gesture.custom_step(HOP_SECONDS * 8.0)
	_gesture = create_tween()
	return _gesture


func _nod_while_talking(delta: float) -> void:
	if _talk_share <= 0.0:
		return
	_talk_share = maxf(0.0, _talk_share - delta * 4.0)
	scale.y = 1.0 + sin(_talk_clock * TALK_RATE) * TALK_NOD * _talk_share
	if not is_moved():
		rotation.z = sin(_talk_clock * TALK_RATE * 0.37) * TALK_SWAY * _talk_share


func skeleton() -> Skeleton3D:
	return figure.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D


func look_toward(spot: Vector3) -> void:
	var way: Vector3 = spot - global_position
	_neck().toward(angle_difference(rotation.y, atan2(way.x, way.z)))


func look_ahead() -> void:
	_neck().toward(0.0)


func take_pose(wanted: StringName, pace: float = 1.0, from: float = 0.0) -> void:
	if _clips == null:
		return
	_clips.speed_scale = pace
	if pose != wanted:
		pose = wanted
		_clips.play(wanted, BLEND_SECONDS)
		if from > 0.0:
			_clips.seek(from)


func _neck() -> HeadTurn:
	if _head == null:
		_head = HeadTurn.of(skeleton())
	return _head


func _breathe_in_place() -> void:
	for mesh: MeshInstance3D in KitModel.meshes(figure):
		var paint: ShaderMaterial = mesh.get_active_material(0) as ShaderMaterial
		paint.set_shader_parameter(&"anchor_y", mesh.mesh.get_aabb().position.y)
		paint.set_shader_parameter(&"breath", BREATH)


func _heading_angle() -> float:
	return atan2(heading.x, heading.z)
