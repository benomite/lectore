class_name LivingFigure
extends Node3D

const PAINTING_PATH: String = "res://assets/art/phrases/%s_%s_v1.png"
const ALONE: String = "seul"
const PAINTED_VERBS: Dictionary = {"avoir": "avoir", "être": "etre"}
const HEIGHT: float = 3.3
const SQUASHED: Vector3 = Vector3(1.25, 0.6, 1.0)
const STRETCHED: Vector3 = Vector3(0.9, 1.12, 1.0)
const PAINT_COLORS: PackedColorArray = [Color("#E8A33D"), Color("#D4553A"), Color("#5B8FB0"), Color("#7FA65A"), Color("#FFFBF0")]

var figure: String = ""
var shown: String = ""

var _card: MeshInstance3D = MeshInstance3D.new()
var _paint_burst: CPUParticles3D = _burst_of_paint()
var _tween: Tween


func _ready() -> void:
	add_child(_card)
	add_child(_paint_burst)


func stand_alone(who: String) -> void:
	if who == figure and shown == ALONE:
		return
	figure = who
	_change_to(ALONE)


func become(verb: String) -> void:
	_change_to(PAINTED_VERBS[verb])
	_paint_burst.restart()


func become_with_joy(verb: String) -> void:
	become(verb)
	for hop: int in 2:
		_tween.tween_property(_card, "position:y", 0.22, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_card, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _change_to(state: String) -> void:
	shown = state
	var card: QuadMesh = _painted_card(load(PAINTING_PATH % [figure, state]) as Texture2D)
	_restart_tween()
	if _card.mesh == null:
		_card.mesh = card
	_tween.tween_property(_card, "scale", SQUASHED, 0.12)
	_tween.tween_callback(func() -> void: _card.mesh = card)
	_tween.tween_property(_card, "scale", STRETCHED, 0.14)
	_tween.tween_property(_card, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _restart_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_card.position = Vector3.ZERO
	_tween = create_tween()


func _painted_card(painting: Texture2D) -> QuadMesh:
	var card: QuadMesh = PaintedGroup.card(painting, HEIGHT)
	var material: ShaderMaterial = card.material as ShaderMaterial
	material.set_shader_parameter(&"washed_out_from", 0.2)
	material.set_shader_parameter(&"washed_out_at", 0.1)
	material.set_shader_parameter(&"sunlight", 0.95)
	return card


func _burst_of_paint() -> CPUParticles3D:
	var drop := SphereMesh.new()
	drop.radius = 0.07
	drop.height = 0.14
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = paint
	var burst := CPUParticles3D.new()
	burst.mesh = drop
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 36
	burst.lifetime = 0.9
	burst.position = Vector3(0.0, HEIGHT * 0.45, 0.1)
	burst.spread = 180.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 4.5
	burst.scale_amount_min = 0.5
	burst.scale_amount_max = 1.6
	burst.color_initial_ramp = _paint_colors()
	return burst


func _paint_colors() -> Gradient:
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	for i: int in PAINT_COLORS.size():
		offsets.append(float(i) / PAINT_COLORS.size())
	ramp.offsets = offsets
	ramp.colors = PAINT_COLORS
	return ramp
