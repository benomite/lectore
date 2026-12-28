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
const BOARD: Vector3 = Vector3(3.1, 1.3, 0.08)
const BOARD_HEIGHTS: Array[float] = [0.95, 2.45, 3.95]
const STREET_BOARD: int = 2
const PLACE_BOARD_HEIGHT: float = 3.95
const POST_TOP_MARGIN: float = 0.5
const SIGN_FRONT: float = 0.9
const SIGN_ASIDE: float = 2.2

const CROSSINGS: Array[Dictionary] = [
	{"at": Vector2(-12.5, -2.2), "street": "bakery", "arrows": [["PostOffice", RIGHT], ["HouseA", LEFT]]},
	{"at": Vector2(-25.0, -2.2), "street": "library", "arrows": [["HouseA", RIGHT], ["HouseF", LEFT]]},
	{"at": Vector2(33.0, -2.4), "street": "river", "arrows": [["HouseB", LEFT], ["HouseD", LEFT]]},
	{"at": Vector2(28.0, 2.4), "street": "mill", "arrows": [["HouseD", RIGHT]]},
	{"at": Vector2(-4.5, 15.9), "street": "garden", "arrows": [["HouseC", LEFT], ["HouseE", RIGHT]]},
	{"at": Vector2(8.5, 15.9), "street": "farm", "arrows": [["HouseE", RIGHT]]},
	{"at": Vector2(3.0, 21.3), "street": "pond", "arrows": [["HouseE", RIGHT], ["Pond", LEFT]]},
]
## Où se plante le panneau de chaque lieu : au sol, juste devant la façade du bâtiment (x, z).
const PLACE_SPOTS: Dictionary = {
	"PostOffice": Vector2(0.0, -10.0 + SIGN_FRONT),
	"HouseA": Vector2(-17.0, -5.0 + SIGN_FRONT),
	"HouseB": Vector2(15.0, -5.0 + SIGN_FRONT),
	"HouseC": Vector2(-13.0, 11.0 + SIGN_FRONT),
	"HouseD": Vector2(31.0 - SIGN_ASIDE, 6.0 - SIGN_FRONT),
	"HouseE": Vector2(13.0, 11.0 + SIGN_FRONT),
	"HouseF": Vector2(-27.0 - SIGN_ASIDE, 5.5 - SIGN_FRONT),
}

var _signs: Array[WorldText] = []
var _boards: Array[MeshInstance3D] = []


func build(streets: Dictionary, places: Dictionary) -> void:
	for crossing: Dictionary in CROSSINGS:
		_build_crossing(crossing, streets, places)
	for place_id: String in PLACE_SPOTS:
		var spot: Vector2 = PLACE_SPOTS[place_id]
		var root: Node3D = _add_post("PlacePost_%s" % place_id, Vector3(spot.x, 0.0, spot.y), PLACE_BOARD_HEIGHT)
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
	var spot: Vector2 = crossing["at"]
	var root: Node3D = _add_post("Crossing_%s" % street_id, Vector3(spot.x, 0.0, spot.y), BOARD_HEIGHTS[STREET_BOARD])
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
