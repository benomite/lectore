class_name VillageMap
extends CanvasLayer
## La carte du village, vue de dessus (docs/01 « Jeu libre », « Se repérer »). L'enfant la remplit
## en livrant : un lieu livré montre son nom sur une étiquette nette (WordLabel, jamais peinte,
## invariant n°4) ; un lieu pas encore livré reste une tache de brouillard, sans nom. Le facteur est
## marqué d'une flèche. Le bouton de lecture lit l'étiquette visée, ou la plus proche du facteur.
## Aucun bouton de plus : la tournée l'ouvre au tableau de la carte (`interact`) ; `interact` la ferme.

const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const MAP_LAYER: int = 13
const MAP_FONT_SIZE: int = 40
## Marge entre le bord de la carte et les lieux, et taille minimale de la zone représentée (mètres).
const MARGIN_PX: float = 160.0
const MIN_EXTENT: float = 20.0
const PLACE_RADIUS: float = 26.0
const FOG_RADIUS: float = 34.0

signal closed

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech

## Les lieux : [{ "name": "HouseA", "position": Vector2(x, z) }], position au sol dans le monde.
var places: Array[Dictionary] = []
## Le texte de chaque lieu, par nom de nœud (data/round.json « places »).
var names: Dictionary = {}

## Montrer la flèche du facteur. Faux depuis l'écran-titre : pas de facteur dans le village.
var show_postman: bool = true

var _root: Control
var _labels_layer: Control
var _marks: Control
var _postman_mark: Polygon2D
var _labels: Dictionary = {}
var _delivered: Array[String] = []
var _postman_world: Vector2 = Vector2.ZERO
var _aimed: String = ""


func _init() -> void:
	layer = MAP_LAYER
	visible = false
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var paper := ColorRect.new()
	paper.name = "Paper"
	paper.color = Color(Palette.PAPER, 0.97)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(paper)
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_marks)
	_labels_layer = Control.new()
	_labels_layer.name = "Labels"
	_labels_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_labels_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_labels_layer)
	_postman_mark = Polygon2D.new()
	_postman_mark.name = "PostmanMark"
	_postman_mark.polygon = PackedVector2Array([Vector2(0, -22), Vector2(16, 16), Vector2(0, 8), Vector2(-16, 16)])
	_postman_mark.color = Palette.TERRACOTTA
	_marks.add_child(_postman_mark)


func is_open() -> bool:
	return visible


## Ouvre la carte : `delivered` sont les lieux connus, `postman` sa position au sol (x, z).
func open(delivered: Array[String], postman: Vector2) -> void:
	_delivered = delivered
	_postman_world = postman
	_aimed = ""
	visible = true
	rebuild()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func toggle(delivered: Array[String], postman: Vector2) -> void:
	if visible:
		close()
	else:
		open(delivered, postman)


## Redessine la carte : brouillard pour tout lieu, étiquette seulement pour les lieux livrés.
func rebuild() -> void:
	for node: Node in _labels.values():
		node.free()
	_labels.clear()
	for node: Node in _marks.get_children():
		if node != _postman_mark:
			node.free()
	var area: Vector2 = _area()
	for place: Dictionary in places:
		var id: String = str(place["name"])
		var at: Vector2 = _to_map(place["position"], area)
		var known: bool = _delivered.has(id)
		_marks.add_child(_disc(at, PLACE_RADIUS if known else FOG_RADIUS, Color(Palette.OCHRE, 0.9) if known else Color(Palette.SEPIA, 0.12)))
		if known:
			_add_label(id, at)
	_postman_mark.visible = show_postman
	_postman_mark.position = _to_map(_postman_world, area)


## Les lieux d'un village : un par bâtiment, position au sol lue dans la scène (hors arbre ou non).
static func places_of(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node is Building:
			var at: Vector3 = (node as Building).position
			var parent: Node = node.get_parent()
			while parent is Node3D and parent != world.get_parent():
				at = (parent as Node3D).transform * at
				parent = parent.get_parent()
			out.append({"name": String(node.name), "position": Vector2(at.x, at.z)})
	return out


## Les noms affichés (un par lieu livré), dans l'ordre des lieux.
func label_texts() -> Array[String]:
	var out: Array[String] = []
	for place: Dictionary in places:
		var label: WordLabel = _labels.get(str(place["name"])) as WordLabel
		if label != null:
			out.append(label.text)
	return out


func label_for(place: String) -> WordLabel:
	return _labels.get(place) as WordLabel


## Le facteur a bougé : sa marque suit.
func set_postman(postman: Vector2) -> void:
	_postman_world = postman
	if visible:
		_postman_mark.position = _to_map(_postman_world, _area())


## Vise une étiquette : `read_aloud` lira celle-là. Rend faux si ce lieu n'a pas d'étiquette.
func aim(place: String) -> bool:
	if not _labels.has(place):
		return false
	_aimed = place
	return true


## Le centre, sur l'écran de la carte, de la marque du facteur.
func postman_mark_position() -> Vector2:
	return _postman_mark.position


## Lit l'étiquette visée, sinon celle qui est la plus proche du facteur. Rend le texte lu.
func read_aloud() -> String:
	var target: WordLabel = _labels.get(_aimed) as WordLabel
	if target == null:
		target = nearest_label(_postman_mark.position)
	if target == null:
		return ""
	var text: String = target.read_text()
	speaker.call(text)
	return text


func nearest_label(point: Vector2) -> WordLabel:
	var best: WordLabel = null
	var best_distance: float = INF
	for label_node: Node in _labels.values():
		var label: WordLabel = label_node as WordLabel
		var distance: float = label.get_rect().get_center().distance_to(point)
		if distance < best_distance:
			best = label
			best_distance = distance
	return best


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"read_aloud"):
		read_aloud()
		get_viewport().set_input_as_handled()


# --- Interne ---


func _add_label(place: String, at: Vector2) -> void:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	label.name = place
	label.world_anchored = true  # pas de curseur : visée par proximité, comme les textes du monde
	_labels_layer.add_child(label)
	label.text = str(names.get(place, place))
	label.get_node("Text").add_theme_font_size_override("font_size", MAP_FONT_SIZE)
	label.reset_size()
	label.position = at + Vector2(-label.size.x / 2.0, PLACE_RADIUS + 8.0)
	_labels[place] = label


func _disc(at: Vector2, radius: float, color: Color) -> Panel:
	var disc := Panel.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(radius))
	disc.add_theme_stylebox_override("panel", style)
	disc.size = Vector2.ONE * radius * 2.0
	disc.position = at - Vector2.ONE * radius
	return disc


func _area() -> Vector2:
	var size: Vector2 = _root.size
	if size.x < 1.0 or size.y < 1.0:
		size = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	return size


## Position au sol (x, z) → point de l'écran : le nord en haut, le village centré, à l'échelle.
func _to_map(world: Vector2, area: Vector2) -> Vector2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for place: Dictionary in places:
		var p: Vector2 = place["position"]
		low = Vector2(minf(low.x, p.x), minf(low.y, p.y))
		high = Vector2(maxf(high.x, p.x), maxf(high.y, p.y))
	if places.is_empty():
		low = Vector2.ZERO
		high = Vector2.ZERO
	var extent := Vector2(maxf(high.x - low.x, MIN_EXTENT), maxf(high.y - low.y, MIN_EXTENT))
	var scale_px: float = minf((area.x - 2.0 * MARGIN_PX) / extent.x, (area.y - 2.0 * MARGIN_PX) / extent.y)
	var center: Vector2 = (low + high) / 2.0
	return area / 2.0 + (world - center) * scale_px


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
