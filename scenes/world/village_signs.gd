class_name VillageSigns
extends Node3D

const WORLD_TEXT: PackedScene = preload("res://scenes/ui/world_text.tscn")
const LEFT: int = -1
const RIGHT: int = 1
const LEFT_ARROW: String = "←"
const RIGHT_ARROW: String = "→"
const READ_RADIUS: float = 6.5
const POST_THICKNESS: float = 0.14
const BOARD: Vector3 = Vector3(2.4, 0.68, 0.08)
const BOARD_HEIGHTS: Array[float] = [0.95, 1.7, 2.45]
const PLANKS: Texture2D = preload("res://assets/art/faces/wall_wood_v1.png")
const HONEY_WOOD: Color = Color(1.0, 0.76, 0.56)
const WOOD_AROUND_THE_PAPER: float = 0.12
const NAILED_BY_HAND: float = 0.022
const PAPER_FORWARD: float = 0.006
const POST_TOP_MARGIN: float = 0.5

const CROSSINGS: Array[Dictionary] = [
	{"at": Vector2(12.6, -2.6), "street": "bakery", "arrows": [["HouseB", RIGHT], ["HouseA", LEFT]]},
	{"at": Vector2(-12.4, -2.9), "street": "library", "arrows": [["PostOffice", RIGHT], ["HouseF", LEFT]]},
	{"at": Vector2(24.2, -2.3), "street": "mill", "arrows": [["HouseB", LEFT], ["HouseD", RIGHT]]},
	{"at": Vector2(35.6, 2.6), "street": "river", "arrows": [["HouseD", LEFT]]},
	{"at": Vector2(3.0, 18.2), "street": "garden", "arrows": [["HouseE", LEFT], ["HouseC", RIGHT]]},
	{"at": Vector2(-10.0, 17.2), "street": "farm", "arrows": [["HouseE", LEFT]]},
	{"at": Vector2(-2.6, 25.4), "street": "pond", "arrows": [["HouseE", LEFT], ["Pond", RIGHT]]},
]
const READING: StringName = &"reading"
const PLACE_IDS: Array[String] = ["PostOffice", "HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
const PLACE_SIGN: Vector3 = Vector3(1.62, 0.56, 0.05)
const PLACE_SIGN_HEIGHT: float = 2.6
const UNDER_A_LOW_ROOF: Dictionary = {"HouseC": 2.27, "HouseE": 2.01}
const PLACE_RAIL: Vector3 = Vector3(1.72, 0.05, 0.09)

var _signs: Array[WorldText] = []
var _boards: Array[MeshInstance3D] = []
var _crossings: Array[Node3D] = []
var _perches: Dictionary = {}
var _place_boards: Dictionary = {}


func build(streets: Dictionary, places: Dictionary) -> void:
	for crossing: Dictionary in CROSSINGS:
		_build_crossing(crossing, streets, places)
	for place_id: String in PLACE_IDS:
		_hang_place_sign(place_id, str(places.get(place_id, "")))


func signs() -> Array[WorldText]:
	return _signs


func boards() -> Array[MeshInstance3D]:
	return _boards


func crossings() -> Array[Node3D]:
	return _crossings


func make_room_for(doorstep: Doorstep, place_id: String) -> void:
	for crossing: Node3D in _crossings:
		crossing.visible = not doorstep.is_hidden_by(crossing)
	(_place_boards[place_id] as Node3D).visible = false


func bring_back() -> void:
	for hidden: Node3D in _crossings + _place_boards.values():
		hidden.visible = true


func reading_of(crossing: Node3D) -> String:
	return str(crossing.get_meta(READING))


func perch_over(place_id: String) -> Vector3:
	return _perches[place_id]


func update_near(postman_ground: Vector3, free_to_read: bool) -> void:
	for sign_text: WorldText in _signs:
		var offset: Vector3 = sign_text.global_position - postman_ground
		sign_text.aimable = free_to_read and Vector2(offset.x, offset.z).length() <= READ_RADIUS


static func written_board(board_name: String, size: Vector3, text: String, spoken_text: String = "", pointing: int = SignPlank.NO_POINT) -> MeshInstance3D:
	var board: MeshInstance3D = MeshInstance3D.new()
	board.name = "Board_%s" % board_name
	board.mesh = SignPlank.cut(size, pointing, hash(board_name))
	var planks: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, PLANKS)
	planks.set_shader_parameter(&"tint", HONEY_WOOD)
	board.set_surface_override_material(0, planks)
	var words: WorldText = WORLD_TEXT.instantiate() as WorldText
	words.name = board_name
	words.text = text
	words.spoken_text = spoken_text
	words.sheet = Vector2(size.x, size.y) - Vector2.ONE * WOOD_AROUND_THE_PAPER
	words.position.z = size.z * 0.5 + PAPER_FORWARD
	board.add_child(words)
	return board


func _build_crossing(crossing: Dictionary, streets: Dictionary, places: Dictionary) -> void:
	var street_id: String = str(crossing["street"])
	var spot: Vector2 = crossing["at"]
	var arrows: Array = crossing["arrows"]
	var top_board: float = BOARD_HEIGHTS[arrows.size()]
	var root: Node3D = _add_post("Crossing_%s" % street_id, VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)), top_board)
	_add_board(root, "Street_%s" % street_id, top_board, str(streets.get(street_id, "")), "")
	var names: Array = [str(streets.get(street_id, ""))]
	for i: int in arrows.size():
		var place_name: String = str(places.get(str(arrows[i][0]), ""))
		var arrow_text: String = "%s %s" % [LEFT_ARROW, place_name] if arrows[i][1] == LEFT else "%s %s" % [place_name, RIGHT_ARROW]
		_add_board(root, "Arrow_%s_%d" % [street_id, i], BOARD_HEIGHTS[i], arrow_text, place_name, arrows[i][1])
		names.append(place_name)
	root.set_meta(READING, ". ".join(names) + ".")
	_crossings.append(root)


func _hang_place_sign(place_id: String, text: String) -> void:
	var building: HeroBuilding = get_parent().find_child(place_id, true, false) as HeroBuilding
	var door_x: float = building.door().position.x
	var height: float = UNDER_A_LOW_ROOF.get(place_id, PLACE_SIGN_HEIGHT)
	var wall_z: float = building.front_of(Rect2(Vector2(door_x, height) - Vector2(PLACE_SIGN.x, PLACE_SIGN.y) * 0.5, Vector2(PLACE_SIGN.x, PLACE_SIGN.y)))
	var board: MeshInstance3D = written_board("Place_%s" % place_id, PLACE_SIGN, text)
	board.position = Vector3(door_x, height, wall_z + PLACE_SIGN.z * 0.5)
	building.add_child(board)
	_remember(board)
	_place_boards[place_id] = board
	var rail: MeshInstance3D = NoticeBoard.part("Rail_Place_%s" % place_id, PLACE_RAIL, NoticeBoard.DARK_WOOD)
	rail.position = Vector3(door_x, height + (PLACE_SIGN.y + PLACE_RAIL.y) * 0.5, wall_z + PLACE_RAIL.z * 0.5)
	building.add_child(rail)
	_perches[place_id] = rail.global_transform * (Vector3.UP * PLACE_RAIL.y * 0.5)


func _add_post(post_name: String, at: Vector3, top_board_height: float) -> Node3D:
	var root := Node3D.new()
	root.name = post_name
	root.position = at
	add_child(root)
	var height: float = top_board_height + BOARD.y * 0.5 + POST_TOP_MARGIN
	var post: MeshInstance3D = NoticeBoard.part("Post", Vector3(POST_THICKNESS, height, POST_THICKNESS), NoticeBoard.DARK_WOOD)
	post.position = Vector3(0.0, height * 0.5, -BOARD.z)
	root.add_child(post)
	Solids.furniture(root, [Solids.post(POST_THICKNESS)])
	return root


func _add_board(root: Node3D, board_name: String, height: float, text: String, spoken_text: String, pointing: int = SignPlank.NO_POINT) -> void:
	var board: MeshInstance3D = written_board(board_name, BOARD, text, spoken_text, pointing)
	board.position = Vector3(0.0, height, 0.0)
	board.rotation.z = NAILED_BY_HAND * signf(sin(height * 5.0 + root.position.x))
	root.add_child(board)
	_remember(board)


func _remember(board: MeshInstance3D) -> void:
	_boards.append(board)
	_signs.append(board.get_child(0) as WorldText)
