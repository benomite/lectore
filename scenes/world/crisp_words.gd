class_name CrispWords
extends SubViewportContainer
## La vue peinte du monde 3D. Elle dit au filtre aquarelle où sont les feuilles écrites, pour qu'il laisse
## leurs mots exactement comme ils sont (invariant n°3).

const MOST_SHEETS: int = 32

@onready var _world: SubViewport = $World


func _process(_delta: float) -> void:
	var corners := PackedVector2Array()
	for sheet: PackedVector2Array in sheets_on_screen():
		corners.append_array(sheet)
	var filter: ShaderMaterial = material as ShaderMaterial
	filter.set_shader_parameter(&"sheet_count", corners.size() / 4)
	if not corners.is_empty():
		filter.set_shader_parameter(&"sheet_corners", corners)


func sheets_on_screen() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	var camera: Camera3D = _world.get_camera_3d()
	if camera == null or not is_visible_in_tree():
		return found
	var screen: Vector2 = _world.get_visible_rect().size
	for node: Node in get_tree().get_nodes_in_group(WorldText.SHEETS):
		var words: WorldText = node as WorldText
		if words.get_viewport() != _world or not words.is_visible_in_tree() or found.size() == MOST_SHEETS:
			continue
		var corners: PackedVector2Array = words.corners_on_screen(camera)
		if not corners.is_empty() and _touches(corners, screen):
			found.append(corners)
	return found


func _touches(corners: PackedVector2Array, screen: Vector2) -> bool:
	var around := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		around = around.expand(corner)
	return around.intersects(Rect2(Vector2.ZERO, screen))
