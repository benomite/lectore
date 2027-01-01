class_name PencilSketch
extends MeshInstance3D

const GRAPHITE: Color = Color("#241C17")
const FAINT: float = 0.16
const SURE: float = 0.42

var _pencil: StandardMaterial3D = StandardMaterial3D.new()


func _init() -> void:
	name = "Sketch"
	_pencil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pencil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	material_override = _pencil
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func draw(part: MachinePart, holds_on: bool) -> void:
	visible = part != null
	if part == null:
		return
	mesh = PartShapes.turning(part.kind)
	transform = part.standing()
	_pencil.albedo_color = Color(GRAPHITE, SURE if holds_on else FAINT)
