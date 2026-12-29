class_name VillagePlace
extends Node3D
## Un lieu du village qui s'ouvre au fil des tournées (#193, docs/01 « Jeu libre », data/village_growth.json,
## étape de sorte `place`). Fermé, il est entouré d'une clôture et sa barrière (`Barrier`) barre le portail ;
## un panneau net (WorldText, jamais peint : invariant n°3) dit « Fermé… pour l'instant ! ». Une fois
## l'étape débloquée, la barrière disparaît, on entre, et le panneau porte le nom du lieu. Les deux
## textes viennent de data/round.json (`closed_sign`, `places`) : ils sont lus par `read_aloud` et
## passent par le pipeline de voix. Le lieu est une étape de croissance : il ne se referme pas.
##
## Le décor est un étang clôturé, posé dans le coin libre du village : jamais sur un trajet de livraison
## (la clôture reste à plus de deux mètres des lignes poste → maison, qui longent la façade des maisons),
## jamais au premier plan d'une caméra (#249). Le portail est du côté -z du lieu.

const WORLD_TEXT: PackedScene = preload("res://scenes/ui/world_text.tscn")
## Demi-dimensions de l'enclos (x, z) et largeur du portail, en mètres.
const HALF: Vector2 = Vector2(1.3, 1.1)
const GATE_WIDTH: float = 1.6
const FENCE_HEIGHT: float = 0.75
const PICKET: Vector2 = Vector2(0.1, 0.05)
const PICKET_GAP: float = 0.2
const RAIL_HEIGHTS: Array[float] = [0.22, 0.55]
const WHITE_WOOD: Color = Color(1.0, 0.97, 0.9)
const FENCE_THICKNESS: float = 0.14
const SIGN_HEIGHT: float = 1.35
const SIGN_BOARD: Vector3 = Vector3(1.9, 0.42, 0.06)
const SIGN_FONT: int = 30
## Distance (au sol) au portail à laquelle le panneau se montre.
const SIGN_RADIUS: float = 6.0

## Le nom du nœud du lieu dans les données (`target` de l'étape de croissance).
@export var place_id: String = "Pond"

var closed_text: String = ""
var place_name: String = ""

var _sign: WorldText
var _open: bool = false


func _ready() -> void:
	_build_pond()
	_build_fence()
	_sign = WORLD_TEXT.instantiate() as WorldText
	_sign.name = "Sign"
	_sign.position = Vector3(0, SIGN_HEIGHT, HALF.y + SIGN_BOARD.z)
	_sign.board = Vector2(SIGN_BOARD.x, SIGN_BOARD.y)
	_sign.font_size = SIGN_FONT
	_build_sign_board()
	_sign.visible = false  # le panneau se montre quand on s'approche (`update_near`)
	add_child(_sign)
	_apply()


## Les textes du lieu (data/round.json) : le panneau fermé et le nom.
func configure(closed: String, name_text: String) -> void:
	closed_text = closed
	place_name = name_text
	if is_node_ready():
		_apply()


## `open_places` : les lieux ouverts (`GameState.open_places()`). Le lieu s'ouvre s'il y est.
func refresh(open_places: Array[String]) -> void:
	_open = open_places.has(place_id)
	if is_node_ready():
		_apply()


## Le panneau n'est visé par `read_aloud` que près du portail : de loin, le bouton de lecture
## relit la consigne de la tournée, pas ce panneau.
func update_near(postman_ground: Vector3) -> void:
	if _sign == null:
		return
	var to_gate: Vector3 = _sign.global_position - postman_ground
	_sign.visible = Vector2(to_gate.x, to_gate.z).length() <= SIGN_RADIUS


func is_open() -> bool:
	return _open


## La barrière du portail, ou null une fois le lieu ouvert.
func barrier() -> StaticBody3D:
	return get_node_or_null(^"Barrier") as StaticBody3D


## Le texte du panneau : « Fermé… pour l'instant ! » ou le nom du lieu.
func sign_text() -> String:
	return _sign.text if _sign != null else ""


func _apply() -> void:
	var gate: StaticBody3D = barrier()
	if _open and gate != null:
		remove_child(gate)
		gate.queue_free()
	elif not _open and gate == null:
		_build_barrier()
	if _sign != null:
		_sign.text = place_name if _open else closed_text


# --- Décor (volumes simples en faces peintes, teintées aux couleurs de Palette) ---


func _build_sign_board() -> void:
	var board: MeshInstance3D = NoticeBoard.part("SignBoard", SIGN_BOARD, NoticeBoard.WOOD)
	board.position = Vector3(0.0, SIGN_HEIGHT, HALF.y)
	add_child(board)
	for side: float in [-0.5, 0.5]:
		var post: MeshInstance3D = NoticeBoard.part("SignPost", Vector3(NoticeBoard.POST, SIGN_HEIGHT, NoticeBoard.POST), NoticeBoard.DARK_WOOD)
		post.position = Vector3(SIGN_BOARD.x * side * 0.9, SIGN_HEIGHT * 0.5, HALF.y - NoticeBoard.POST)
		add_child(post, true)


func _build_pond() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.9
	mesh.bottom_radius = 0.9
	mesh.height = 0.04
	water.mesh = mesh
	water.set_surface_override_material(0, _material(PaintedFace.GROUND, Palette.RIVER_BLUE))
	water.scale = Vector3(1.1, 1.0, 0.8)
	water.position = Vector3(0, 0.03, 0.1)
	add_child(water)


func _build_fence() -> void:
	var fence := StaticBody3D.new()
	fence.name = "Fence"
	add_child(fence)
	var side: float = (HALF.x * 2.0 - GATE_WIDTH) / 2.0
	var left_x: float = -(GATE_WIDTH / 2.0 + side / 2.0)
	_add_piece(fence, "NorthLeft", Vector3(side, FENCE_HEIGHT, FENCE_THICKNESS), Vector3(left_x, 0, -HALF.y))
	_add_piece(fence, "NorthRight", Vector3(side, FENCE_HEIGHT, FENCE_THICKNESS), Vector3(-left_x, 0, -HALF.y))
	_add_piece(fence, "South", Vector3(HALF.x * 2.0, FENCE_HEIGHT, FENCE_THICKNESS), Vector3(0, 0, HALF.y))
	_add_piece(fence, "West", Vector3(FENCE_THICKNESS, FENCE_HEIGHT, HALF.y * 2.0), Vector3(-HALF.x, 0, 0))
	_add_piece(fence, "East", Vector3(FENCE_THICKNESS, FENCE_HEIGHT, HALF.y * 2.0), Vector3(HALF.x, 0, 0))


func _build_barrier() -> void:
	var gate := StaticBody3D.new()
	gate.name = "Barrier"
	add_child(gate)
	_add_piece(gate, "Gate", Vector3(GATE_WIDTH, FENCE_HEIGHT, FENCE_THICKNESS * 1.5), Vector3(0, 0, -HALF.y), Palette.TERRACOTTA)


func _add_piece(body: StaticBody3D, piece_name: String, size: Vector3, at: Vector3, color: Color = WHITE_WOOD) -> void:
	var piece := Node3D.new()
	piece.name = piece_name
	piece.position = at + Vector3.UP * size.y / 2.0
	body.add_child(piece)
	_raise_pickets(piece, size, color)
	var shape := CollisionShape3D.new()
	shape.name = piece_name + "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = piece.position
	body.add_child(shape)


func _raise_pickets(piece: Node3D, size: Vector3, color: Color) -> void:
	var along_x: bool = size.x >= size.z
	var length: float = maxf(size.x, size.z)
	var direction: Vector3 = Vector3.RIGHT if along_x else Vector3.BACK
	for height: float in RAIL_HEIGHTS:
		_plank(piece, Vector3(length, PICKET.y, PICKET.y), Vector3.UP * (height - size.y / 2.0), along_x, color)
	var count: int = maxi(2, roundi(length / PICKET_GAP))
	for i: int in count:
		var offset: float = lerpf(-0.5, 0.5, float(i) / (count - 1)) * (length - PICKET.x)
		_plank(piece, Vector3(PICKET.x, size.y, PICKET.y), direction * offset, along_x, color)


func _plank(piece: Node3D, size: Vector3, at: Vector3, along_x: bool, color: Color) -> void:
	var plank: MeshInstance3D = NoticeBoard.part("Plank", size, color)
	plank.position = at
	plank.rotation.y = 0.0 if along_x else PI * 0.5
	piece.add_child(plank, true)


## Une face peinte (jamais un aplat : invariant n°3), teintée à la couleur du décor.
func _material(kind: StringName, tint: Color) -> ShaderMaterial:
	var material: ShaderMaterial = PaintedFace.material(kind)
	material.set_shader_parameter(&"tint", tint)
	return material
