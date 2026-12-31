class_name Doorway
extends MeshInstance3D

const SHADER: Shader = preload("res://shaders/doorway.gdshader")

var to_the_other_side: Vector3

var _beyond: SubViewport = SubViewport.new()
var _eye: Camera3D = Camera3D.new()


static func through(size: Vector2, offset: Vector3) -> Doorway:
	var doorway: Doorway = Doorway.new()
	var opening: QuadMesh = QuadMesh.new()
	opening.size = size
	doorway.mesh = opening
	doorway.to_the_other_side = offset
	return doorway


func _ready() -> void:
	name = "Doorway"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beyond.name = "Beyond"
	_beyond.msaa_3d = Viewport.MSAA_4X
	_beyond.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_beyond)
	_beyond.add_child(_eye)
	_eye.current = true
	var glass: ShaderMaterial = ShaderMaterial.new()
	glass.shader = SHADER
	glass.set_shader_parameter(&"beyond", _beyond.get_texture())
	material_override = glass
	visible = false


func open_up(opened: bool) -> void:
	visible = opened
	_beyond.size = get_viewport().size if opened else Vector2i(2, 2)
	_beyond.render_target_update_mode = SubViewport.UPDATE_ALWAYS if opened else SubViewport.UPDATE_DISABLED


func look_through(camera: Camera3D) -> void:
	_eye.global_transform = camera.global_transform.translated(to_the_other_side)
	_eye.fov = camera.fov
	_eye.near = camera.near
	_eye.far = camera.far


func never_shows(layer: int) -> void:
	_eye.set_cull_mask_value(layer, false)


func eye() -> Vector3:
	return _eye.global_position
