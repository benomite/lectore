class_name WorldText
extends Node3D

const SHEETS: StringName = &"world_text_sheets"
const PAPER: Shader = preload("res://shaders/paper_sheet.gdshader")
const LETTER_HEIGHT: float = 0.28
const FONT_SIZE: int = 96
const LETTERS_FORWARD: float = 0.004
const MARGIN: Vector2 = Vector2(0.05, 0.03)
const LINE_SPACING: float = -14.0
const LETTERS: Font = preload("res://assets/fonts/Andika-Bold.ttf")
const DAYLIGHT: StringName = &"daylight_on_words"
const LOOK_ACROSS: Array[float] = [-0.45, 0.0, 0.45]
const SEEN_FROM_THE_SIDE: float = 0.4

@export var text: String = "":
	set(value):
		text = value
		if _letters != null:
			_letters.text = value

@export var spoken_text: String = ""

@export var letter_height: float = LETTER_HEIGHT
@export var sheet: Vector2 = Vector2(2.1, 0.56)

var face: Mesh
var arrow_point: float = 0.0

var aimable: bool = true

var _letters: Label3D


func _ready() -> void:
	add_to_group(SHEETS)
	add_to_group(WordLabel.TARGET_GROUP)
	_letters = _written_letters()
	add_child(_letters)
	add_child(_paper())


func read_text() -> String:
	return spoken_text if not spoken_text.strip_edges().is_empty() else text


func letters_size() -> Vector2:
	var box: AABB = _letters.get_aabb()
	return Vector2(box.size.x, box.size.y)


func is_readable() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return aimable and camera != null and is_visible_in_tree() and not text.strip_edges().is_empty() \
			and camera.is_position_in_frustum(global_position) and _is_in_sight_of(camera)


func gap_to_the_aim(aim_from_center: Vector2) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.unproject_position(global_position).distance_to(get_viewport().get_visible_rect().size * 0.5 + aim_from_center)


func corners_on_screen(camera: Camera3D) -> PackedVector2Array:
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		var point: Vector3 = global_transform * Vector3(sheet.x * corner.x, sheet.y * corner.y, 0.0)
		if camera.is_position_behind(point):
			return PackedVector2Array()
		corners.append(camera.unproject_position(point))
	return corners


func _paper() -> MeshInstance3D:
	var paper := ShaderMaterial.new()
	paper.shader = PAPER
	paper.set_shader_parameter(&"paper_color", Palette.SIGN_PAINT)
	paper.set_shader_parameter(&"wash_color", Palette.TERRACOTTA)
	paper.set_shader_parameter(&"ink_color", Palette.TEXT)
	paper.set_shader_parameter(&"sheet", sheet)
	paper.set_shader_parameter(&"words", _room_for_the_words())
	paper.set_shader_parameter(&"arrow_point", arrow_point)
	paper.set_shader_parameter(&"seed", float(hash(text) % 97))
	var page := MeshInstance3D.new()
	page.name = "Paper"
	page.mesh = face if face != null else _flat_sheet()
	page.material_override = paper
	page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return page


func _room_for_the_words() -> Vector2:
	return LETTERS.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, _letters.width, FONT_SIZE) * _letters.pixel_size


func _flat_sheet() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = sheet
	return quad


func _written_letters() -> Label3D:
	var letters := Label3D.new()
	letters.name = "Letters"
	letters.text = text
	letters.font = LETTERS
	letters.font_size = FONT_SIZE
	letters.pixel_size = letter_height / FONT_SIZE
	letters.width = (sheet.x - 2.0 * MARGIN.x) / letters.pixel_size
	letters.autowrap_mode = TextServer.AUTOWRAP_WORD
	letters.line_spacing = LINE_SPACING
	letters.modulate = Palette.TEXT
	letters.outline_size = 0
	letters.double_sided = false
	letters.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	letters.position.z = LETTERS_FORWARD
	return letters


func _is_in_sight_of(camera: Camera3D) -> bool:
	if camera.global_position.direction_to(global_position).dot(-global_basis.z.normalized()) < SEEN_FROM_THE_SIDE:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for across: float in LOOK_ACROSS:
		var from: Vector3 = global_transform * Vector3(sheet.x * across, 0.0, LETTERS_FORWARD)
		var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, camera.global_position, Solids.WALLS | Solids.POSTMAN | Solids.FOLIAGE)
		if not space.intersect_ray(look).is_empty():
			return false
	return true
