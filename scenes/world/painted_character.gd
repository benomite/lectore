class_name PaintedCharacter
extends PaintedModel

const TURN_RATE: float = 12.0
const SETTLED_ANGLE: float = 0.005
const BLEND_SECONDS: float = 0.18
const HOP_HEIGHT: float = 0.22
const HOP_SECONDS: float = 0.15
const WOBBLE_LEAN: float = 0.05
const WOBBLE_SECONDS: float = 0.16
const BOW_RATE: float = 0.35
const GAITS: Array[StringName] = [&"walk", &"run"]
const TALK_RATE: float = 5.3
const SECOND_TALK_RATE: float = 8.9
const TALK_NOD: float = 0.075

var heading: Vector3 = Vector3.BACK
var pose: StringName = &""

var _clips: AnimationPlayer
var _head: HeadTurn
var _body: StandingBody
var _talk_clock: float = 0.0
var _talk_share: float = 0.0
var _gesture: Tween
var _bowed: float = 0.0
var _bow_wanted: float = 0.0


static func named(scene: PackedScene, tall: float) -> PaintedCharacter:
	var character: PaintedCharacter = PaintedCharacter.new()
	character.model = scene
	character.height = tall
	return character


func _ready() -> void:
	super()
	_clips = figure.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _clips == null:
		_body = StandingBody.of(model, figure)
		add_child(_body)
	var face: CrispFace = CrispFace.of(height, skeleton())
	if face.get_parent() == null:
		add_child(face)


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
	var from: float = 0.0
	for lean: float in [WOBBLE_LEAN, -WOBBLE_LEAN, WOBBLE_LEAN * 0.5, 0.0]:
		gesture.tween_method(_lean_to, from, lean, WOBBLE_SECONDS).set_trans(Tween.TRANS_SINE)
		from = lean


func _lean_to(lean: float) -> void:
	if _body != null:
		_body.lean = lean
	else:
		rotation.z = lean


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
	if _talk_share <= 0.0 and is_equal_approx(_bowed, _bow_wanted):
		return
	_bowed = move_toward(_bowed, _bow_wanted, delta * BOW_RATE)
	_talk_share = maxf(0.0, _talk_share - delta * 4.0)
	var nod: float = (sin(_talk_clock * TALK_RATE) + 0.6 * sin(_talk_clock * SECOND_TALK_RATE)) * TALK_NOD * _talk_share + _bowed
	if _body != null:
		_body.nod = nod
	else:
		_neck().nod = nod


func skeleton() -> Skeleton3D:
	return figure.find_child("*Skeleton3D*", true, false) as Skeleton3D


func look_toward(spot: Vector3) -> void:
	var way: Vector3 = spot - global_position
	_neck().toward(angle_difference(rotation.y, atan2(way.x, way.z)))


func look_ahead() -> void:
	_neck().toward(0.0)


func calm_down(clip: StringName, composed_at: float, liveliness: float) -> void:
	var book: AnimationLibrary = _clips.get_animation_library(&"").duplicate()
	var calm: Animation = CalmClip.of(book.get_animation(clip), composed_at, liveliness)
	book.remove_animation(clip)
	book.add_animation(clip, calm)
	_clips.remove_animation_library(&"")
	_clips.add_animation_library(&"", book)


func take_pose(wanted: StringName, pace: float = 1.0, from: float = 0.0) -> void:
	if _clips == null:
		return
	_clips.speed_scale = pace
	if pose != wanted:
		pose = wanted
		_clips.play(wanted, BLEND_SECONDS)
		if from > 0.0:
			_clips.seek(from)


func stride(gait: StringName, pace: float) -> void:
	var share: float = 0.0
	var is_changing_gait: bool = pose != gait and pose in GAITS
	if is_changing_gait:
		share = _clips.current_animation_position / _clips.current_animation_length
	take_pose(gait, pace)
	if is_changing_gait:
		_clips.seek(share * _clips.get_animation(gait).length)


func bow_the_head(amount: float) -> void:
	_bow_wanted = amount


func lean_by(lean: Vector2) -> void:
	figure.rotation = Vector3(lean.x, 0.0, lean.y)


func _neck() -> HeadTurn:
	if _head == null:
		_head = HeadTurn.of(skeleton())
	return _head


func _heading_angle() -> float:
	return atan2(heading.x, heading.z)
