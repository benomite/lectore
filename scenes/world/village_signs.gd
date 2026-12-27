class_name VillageSigns
extends Node3D

const WORLD_TEXT: PackedScene = preload("res://scenes/ui/world_text.tscn")
const LEFT: int = -1
const RIGHT: int = 1
const LEFT_ARROW: String = "←"
const RIGHT_ARROW: String = "→"
const SHOW_RADIUS: float = 6.5
const SIGN_FONT_SIZE: int = 30
const POST_THICKNESS: float = 0.14
const BOARD: Vector3 = Vector3(2.9, 0.78, 0.08)
const BOARD_HEIGHTS: Array[float] = [0.95, 1.8, 2.65]
const STREET_BOARD: int = 2
const PLACE_BOARD_HEIGHT: float = 2.65
const POST_TOP_MARGIN: float = 0.5
const CROSSING_Z: float = 1.0
const PLACE_SIGN_Z: float = 0.9

const CROSSINGS: Array[Dictionary] = [
	{"x": -8.5, "street": "bakery", "arrows": [["PostOffice", LEFT], ["HouseA", RIGHT]]},
	{"x": 0.0, "street": "river", "arrows": [["HouseA", LEFT], ["HouseB", RIGHT]]},
	{"x": 8.5, "street": "garden", "arrows": [["HouseB", LEFT], ["HouseC", RIGHT]]},
	{"x": 27.5, "street": "mill", "arrows": [["HouseD", LEFT], ["HouseE", RIGHT]]},
	{"x": 36.5, "street": "farm", "arrows": [["HouseE", LEFT], ["HouseF", RIGHT]]},
	{"x": 45.5, "street": "library", "arrows": [["HouseF", LEFT]]},
	{"x": 49.0, "street": "pond", "arrows": [["HouseF", LEFT], ["Pond", RIGHT]]},
]
const PLACE_X: Dictionary = {"PostOffice": -13.0, "HouseA": -4.0, "HouseB": 4.0, "HouseC": 13.0, "HouseD": 23.0, "HouseE": 32.0, "HouseF": 41.0}

var _signs: Array[WorldText] = []
var _boards: Array[MeshInstance3D] = []


func build(streets: Dictionary, places: Dictionary) -> void:
	for crossing: Dictionary in CROSSINGS:
		_build_crossing(crossing, streets, places)
	for place_id: String in PLACE_X:
		var root: Node3D = _add_post("PlacePost_%s" % place_id, Vector3(float(PLACE_X[place_id]), 0.0, PLACE_SIGN_Z), PLACE_BOARD_HEIGHT)
		_add_board(root, "Place_%s" % place_id, PLACE_BOARD_HEIGHT, NoticeBoard.WOOD, str(places.get(place_id, "")), "")


func signs() -> Array[WorldText]:
	return _signs


func boards() -> Array[MeshInstance3D]:
	return _boards


func update_near(postman_ground: Vector3, shown: bool) -> void:
	for sign_text: WorldText in _signs:
		var offset: Vector3 = sign_text.global_position - postman_ground
		sign_text.visible = shown and Vector2(offset.x, offset.z).length() <= SHOW_RADIUS


func _build_crossing(crossing: Dictionary, streets: Dictionary, places: Dictionary) -> void:
	var street_id: String = str(crossing["street"])
	var root: Node3D = _add_post("Crossing_%s" % street_id, Vector3(float(crossing["x"]), 0.0, CROSSING_Z), BOARD_HEIGHTS[STREET_BOARD])
	_add_board(root, "Street_%s" % street_id, BOARD_HEIGHTS[STREET_BOARD], NoticeBoard.WOOD, str(streets.get(street_id, "")), "")
	var arrows: Array = crossing["arrows"]
	for i: int in arrows.size():
		var place_name: String = str(places.get(str(arrows[i][0]), ""))
		var arrow_text: String = "%s %s" % [LEFT_ARROW, place_name] if arrows[i][1] == LEFT else "%s %s" % [place_name, RIGHT_ARROW]
		_add_board(root, "Arrow_%s_%d" % [street_id, i], BOARD_HEIGHTS[i], NoticeBoard.ROOF, arrow_text, place_name)


func _add_post(post_name: String, at: Vector3, top_board_height: float) -> Node3D:
	var root := Node3D.new()
	root.name = post_name
	root.position = at
	add_child(root)
	var height: float = top_board_height + BOARD.y * 0.5 + POST_TOP_MARGIN
	var post: MeshInstance3D = NoticeBoard.part("Post", Vector3(POST_THICKNESS, height, POST_THICKNESS), NoticeBoard.DARK_WOOD)
	post.position = Vector3(0.0, height * 0.5, -BOARD.z)
	root.add_child(post)
	return root


func _add_board(root: Node3D, board_name: String, height: float, tint: Color, text: String, spoken_text: String) -> void:
	var board: MeshInstance3D = NoticeBoard.part("Board_%s" % board_name, BOARD, tint)
	board.position = Vector3(0.0, height, 0.0)
	root.add_child(board)
	_boards.append(board)
	var sign_text: WorldText = WORLD_TEXT.instantiate() as WorldText
	sign_text.name = board_name
	sign_text.font_size = SIGN_FONT_SIZE
	sign_text.position = root.position + board.position
	sign_text.text = text
	sign_text.spoken_text = spoken_text
	add_child(sign_text)
	_signs.append(sign_text)
