class_name StandingBody
extends Node

const NECK_HEIGHT: float = 0.74
const HEAD_RADIUS: float = 0.3
const HEAD_RADIUS_BESIDE_A_FISHING_ROD: float = 0.112
const BREATHS: float = 1.7
const CHEST: float = 0.005
const FROM_FOOT_TO_FOOT: float = 0.45
const WEIGHT_SHIFT: float = 0.014
const FARTHEST_GLANCE: float = 0.38
const LONGEST_GLANCE: float = 5.0
const SHORTEST_GLANCE: float = 1.6
const GLANCE_RATE: float = 3.2
const HEAD_TILT: float = 0.35

var nod: float = 0.0
var lean: float = 0.0

var _paints: Array[ShaderMaterial] = []
var _painted: Array[MeshInstance3D] = []
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _clock: float = 0.0
var _side: float = 0.0
var _wanted_side: float = 0.0
var _glance_left: float = 0.0


static func of(model: PackedScene, figure: Node3D) -> StandingBody:
	var body: StandingBody = StandingBody.new()
	body.name = "StandingBody"
	body._chance.seed = hash(model.resource_path)
	body._clock = body._chance.randf() * TAU
	var holds_a_rod: bool = model.resource_path.contains("pecheur")
	for mesh: MeshInstance3D in KitModel.meshes(figure):
		var bounds: AABB = mesh.mesh.get_aabb()
		var paint: ShaderMaterial = mesh.get_active_material(0).duplicate() as ShaderMaterial
		mesh.set_surface_override_material(0, paint)
		paint.set_shader_parameter(&"anchor_y", bounds.position.y)
		paint.set_shader_parameter(&"tall", bounds.size.y)
		paint.set_shader_parameter(&"neck", NECK_HEIGHT)
		paint.set_shader_parameter(&"head_radius", HEAD_RADIUS_BESIDE_A_FISHING_ROD if holds_a_rod else HEAD_RADIUS)
		body._paints.append(paint)
		body._painted.append(mesh)
	return body


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_take_its_paint_back()


func _take_its_paint_back() -> void:
	for mesh: Variant in _painted:
		if is_instance_valid(mesh):
			(mesh as MeshInstance3D).set_surface_override_material(0, null)


func _process(delta: float) -> void:
	live(delta)


func live(seconds: float) -> void:
	_clock += seconds
	_glance_left -= seconds
	if _glance_left <= 0.0:
		_glance_left = _chance.randf_range(SHORTEST_GLANCE, LONGEST_GLANCE)
		_wanted_side = 0.0 if _wanted_side != 0.0 else _chance.randf_range(-FARTHEST_GLANCE, FARTHEST_GLANCE)
	_side = lerpf(_side, _wanted_side, 1.0 - exp(-GLANCE_RATE * seconds))
	var shift: float = sin(_clock * FROM_FOOT_TO_FOOT) * WEIGHT_SHIFT + lean
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter(&"head_turn", Vector3(nod, _side, lean * HEAD_TILT))
		paint.set_shader_parameter(&"weight_shift", shift)
		paint.set_shader_parameter(&"chest", (1.0 + sin(_clock * BREATHS)) * CHEST)


func glance() -> float:
	return _side
