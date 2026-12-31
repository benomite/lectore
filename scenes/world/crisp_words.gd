class_name CrispWords
extends SubViewportContainer

const MOST_SHEETS: int = 32
const MOST_FACES: int = 16
const CARVED: StringName = &"carved_words"

@onready var _world: SubViewport = $World


static func corners_of(face: Node3D, size_of_face: Vector2, camera: Camera3D) -> PackedVector2Array:
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		var point: Vector3 = face.global_transform * Vector3(size_of_face.x * corner.x, size_of_face.y * corner.y, 0.0)
		if camera.is_position_behind(point):
			return PackedVector2Array()
		corners.append(camera.unproject_position(point))
	return corners


func _ready() -> void:
	(material as ShaderMaterial).set_shader_parameter(&"world", _world.get_texture())


func _process(_delta: float) -> void:
	var painted: Array[PackedVector2Array] = sheets_on_screen()
	var carved: Array[PackedVector2Array] = _shown_in(CARVED, MOST_SHEETS - painted.size())
	var filter: ShaderMaterial = material as ShaderMaterial
	filter.set_shader_parameter(&"painted_sheet_count", painted.size())
	filter.set_shader_parameter(&"sheet_count", painted.size() + carved.size())
	var corners := PackedVector2Array()
	for sheet: PackedVector2Array in painted + carved:
		corners.append_array(sheet)
	if not corners.is_empty():
		filter.set_shader_parameter(&"sheet_corners", corners)
	var faces: PackedVector3Array = faces_on_screen()
	filter.set_shader_parameter(&"face_count", faces.size())
	if not faces.is_empty():
		filter.set_shader_parameter(&"faces", faces)


func sheets_on_screen() -> Array[PackedVector2Array]:
	return _shown_in(WorldText.SHEETS, MOST_SHEETS)


func carved_boards_on_screen() -> Array[PackedVector2Array]:
	return _shown_in(CARVED, MOST_SHEETS)


func faces_on_screen() -> PackedVector3Array:
	var found := PackedVector3Array()
	var camera: Camera3D = _world.get_camera_3d()
	if camera == null or not is_visible_in_tree():
		return found
	var screen: Rect2 = _world.get_visible_rect()
	for node: Node in get_tree().get_nodes_in_group(CrispFace.FACES):
		var face: CrispFace = node as CrispFace
		if face.get_viewport() != _world or not face.is_visible_in_tree() or found.size() == MOST_FACES:
			continue
		var circle: Vector3 = face.circle_on_screen(camera)
		if circle.z > 0.0 and screen.grow(circle.z).has_point(Vector2(circle.x, circle.y)):
			found.append(circle)
	return found


func _shown_in(group: StringName, at_most: int) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	var camera: Camera3D = _world.get_camera_3d()
	if camera == null or not is_visible_in_tree():
		return found
	var screen: Vector2 = _world.get_visible_rect().size
	for node: Node in get_tree().get_nodes_in_group(group):
		var written: Node3D = node as Node3D
		if written.get_viewport() != _world or not written.is_visible_in_tree() or found.size() == at_most:
			continue
		var corners: PackedVector2Array = written.call(&"corners_on_screen", camera)
		if not corners.is_empty() and _touches(corners, screen):
			found.append(corners)
	return found


func _touches(corners: PackedVector2Array, screen: Vector2) -> bool:
	var around := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		around = around.expand(corner)
	return around.intersects(Rect2(Vector2.ZERO, screen))
