class_name MagicEasel
extends Node3D

const CANVAS: Vector2 = Vector2(2.7, 2.6)
const CANVAS_FOOT: float = 0.62
const FRAME_WIDTH: float = 0.11
const LEG_THICKNESS: float = 0.1
const LEG_SPREAD: float = 0.95
const WOOD: Color = Color("#A9764A")
const PAPER: Color = Color("#FFF9EC")


func _ready() -> void:
	var top: float = CANVAS_FOOT + CANVAS.y
	_add_board("Paper", Vector3(CANVAS.x, CANVAS.y, 0.05), Vector3(0.0, CANVAS_FOOT + CANVAS.y / 2.0, 0.0), _paper())
	for side: float in [-1.0, 1.0]:
		_add_board("Upright", Vector3(FRAME_WIDTH, CANVAS.y + FRAME_WIDTH, 0.12), Vector3(side * CANVAS.x / 2.0, CANVAS_FOOT + CANVAS.y / 2.0, 0.0), _wood())
		_add_leg(Vector3(side * LEG_SPREAD, 0.0, 0.05), Vector3(side * LEG_SPREAD * 0.35, top + 0.3, -0.16))
	for height: float in [CANVAS_FOOT, top]:
		_add_board("Rail", Vector3(CANVAS.x + FRAME_WIDTH, FRAME_WIDTH, 0.14), Vector3(0.0, height, 0.0), _wood())
	_add_board("Ledge", Vector3(CANVAS.x + 0.3, 0.07, 0.3), Vector3(0.0, CANVAS_FOOT - 0.08, 0.12), _wood())
	_add_leg(Vector3(0.0, 0.0, -1.1), Vector3(0.0, top + 0.2, -0.16))


func largest_height(painting: Texture2D) -> float:
	var room: Vector2 = CANVAS - Vector2.ONE * FRAME_WIDTH * 2.0
	return minf(room.y, room.x * painting.get_height() / painting.get_width())


func _add_leg(foot: Vector3, head: Vector3) -> void:
	var leg: MeshInstance3D = _add_board("Leg", Vector3(LEG_THICKNESS, LEG_THICKNESS, foot.distance_to(head)), (foot + head) / 2.0 + Vector3.FORWARD * 0.06, _wood())
	leg.basis = Basis.looking_at(head - foot, Vector3.RIGHT)


func _add_board(board_name: String, size: Vector3, at: Vector3, paint: Material) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var board: MeshInstance3D = MeshInstance3D.new()
	board.name = board_name
	board.mesh = box
	board.position = at
	board.set_surface_override_material(0, paint)
	add_child(board)
	return board


func _wood() -> ShaderMaterial:
	var wood: ShaderMaterial = PaintedFace.material(PaintedFace.WALL)
	wood.set_shader_parameter(&"tint", WOOD)
	return wood


func _paper() -> StandardMaterial3D:
	var paper: StandardMaterial3D = StandardMaterial3D.new()
	paper.albedo_color = PAPER
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paper
