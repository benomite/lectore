class_name VillageSigns
extends Node3D
## Les panneaux du village (#305, docs/01 « Jeu libre ») : le nom de chaque lieu au-dessus de sa porte, et à
## chaque carrefour un poteau peint qui porte le nom de la rue puis, par flèche, les lieux voisins. Le
## texte est net (WorldText, jamais peint : invariant n°3) ; le bouton de lecture dit le nom seul, sans
## la flèche. Les noms viennent de data/round.json (`signs`) : ils passent par le pipeline de voix.

const WORLD_TEXT: PackedScene = preload("res://scenes/ui/world_text.tscn")
const LEFT: int = -1
const RIGHT: int = 1
const LEFT_ARROW: String = "←"
const RIGHT_ARROW: String = "→"
## Distance (au sol) du facteur à partir de laquelle un panneau se montre.
const SHOW_RADIUS: float = 6.5
const POST_HEIGHT: float = 2.5
const POST_THICKNESS: float = 0.12
const PLANK: Vector3 = Vector3(1.5, 0.34, 0.06)
## Hauteur du centre de chaque planche d'un poteau : la rue, puis les flèches. Un étage fait 0,5 m,
## l'étiquette nette qui y est posée ne recouvre jamais celle d'à côté.
const STREET_HEIGHT: float = 2.2
const ARROW_HEIGHTS: Array[float] = [1.7, 1.2]
const PLACE_SIGN_HEIGHT: float = 3.2
## Les poteaux sont plantés au bord de la chaussée, hors des trajets du facteur.
const CROSSING_Z: float = 1.0
const PLACE_SIGN_Z: float = 1.2

## Chaque carrefour : sa place sur la rue, le nom de sa rue (`signs.streets`), et ses flèches : un lieu
## (`signs.places`) et le côté où il se trouve.
const CROSSINGS: Array[Dictionary] = [
	{"x": -8.5, "street": "bakery", "arrows": [["PostOffice", LEFT], ["HouseA", RIGHT]]},
	{"x": 0.0, "street": "river", "arrows": [["HouseA", LEFT], ["HouseB", RIGHT]]},
	{"x": 8.5, "street": "garden", "arrows": [["HouseB", LEFT], ["HouseC", RIGHT]]},
	{"x": 19.8, "street": "pond", "arrows": [["Pond", LEFT], ["HouseC", LEFT]]},
]
## L'abscisse de chaque bâtiment : son nom se lit au-dessus de sa porte.
const PLACE_X: Dictionary = {"PostOffice": -13.0, "HouseA": -4.0, "HouseB": 4.0, "HouseC": 13.0}

var _signs: Array[WorldText] = []


func build(signs: Dictionary) -> void:
	var streets: Dictionary = signs.get("streets", {})
	var places: Dictionary = signs.get("places", {})
	for crossing: Dictionary in CROSSINGS:
		_build_crossing(crossing, streets, places)
	for place_id: String in PLACE_X:
		_add_text("Place_%s" % place_id, Vector3(float(PLACE_X[place_id]), PLACE_SIGN_HEIGHT, PLACE_SIGN_Z), str(places.get(place_id, "")), "")


func signs() -> Array[WorldText]:
	return _signs


## Un panneau ne se montre que près du facteur : de loin, le bouton de lecture relit la consigne.
func update_near(postman_ground: Vector3) -> void:
	for sign_text: WorldText in _signs:
		var offset: Vector3 = sign_text.global_position - postman_ground
		sign_text.visible = Vector2(offset.x, offset.z).length() <= SHOW_RADIUS


func _build_crossing(crossing: Dictionary, streets: Dictionary, places: Dictionary) -> void:
	var street_id: String = str(crossing["street"])
	var root := Node3D.new()
	root.name = "Crossing_%s" % street_id
	root.position = Vector3(float(crossing["x"]), 0.0, CROSSING_Z)
	add_child(root)
	var post: MeshInstance3D = NoticeBoard.part("Post", Vector3(POST_THICKNESS, POST_HEIGHT, POST_THICKNESS), NoticeBoard.DARK_WOOD)
	post.position = Vector3(0.0, POST_HEIGHT * 0.5, -0.1)
	root.add_child(post)
	_add_plank(root, "StreetPlank", STREET_HEIGHT, NoticeBoard.WOOD)
	_add_text("Street_%s" % street_id, root.position + Vector3(0.0, STREET_HEIGHT, 0.0), str(streets.get(street_id, "")), "")
	var arrows: Array = crossing["arrows"]
	for i: int in arrows.size():
		var place_name: String = str(places.get(str(arrows[i][0]), ""))
		var arrow_text: String = "%s %s" % [LEFT_ARROW, place_name] if arrows[i][1] == LEFT else "%s %s" % [place_name, RIGHT_ARROW]
		_add_plank(root, "ArrowPlank%d" % i, ARROW_HEIGHTS[i], NoticeBoard.ROOF)
		_add_text("Arrow_%s_%d" % [street_id, i], root.position + Vector3(0.0, ARROW_HEIGHTS[i], 0.0), arrow_text, place_name)


func _add_plank(root: Node3D, plank_name: String, height: float, tint: Color) -> void:
	var plank: MeshInstance3D = NoticeBoard.part(plank_name, PLANK, tint)
	plank.position = Vector3(0.0, height, 0.0)
	root.add_child(plank)


func _add_text(text_name: String, at: Vector3, text: String, spoken_text: String) -> void:
	var sign_text: WorldText = WORLD_TEXT.instantiate() as WorldText
	sign_text.name = text_name
	sign_text.position = at
	sign_text.text = text
	sign_text.spoken_text = spoken_text
	add_child(sign_text)
	_signs.append(sign_text)
