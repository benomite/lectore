class_name PaintedCharacter
extends PaintedModel

const TURN_RATE: float = 12.0
const SETTLED_ANGLE: float = 0.005
const BLEND_SECONDS: float = 0.18
const BREATH: float = 0.012

var heading: Vector3 = Vector3.BACK
var pose: StringName = &""

var _clips: AnimationPlayer
var _head: HeadTurn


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


func face(direction: Vector3) -> void:
	var ground: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if ground.length_squared() > 0.0001:
		heading = ground.normalized()


func face_at_once(direction: Vector3) -> void:
	face(direction)
	rotation.y = _heading_angle()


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
