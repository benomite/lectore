class_name VegetableBed
extends MeshInstance3D
## Un carré de légumes de la place (#199) : un bac de bois surélevé, rempli de terre, avec des rangs de
## choux et de fanes de carottes qui dépassent, feuille à feuille (`LeafRosette`). Le
## bac arrête le facteur (il ne marche pas dans les légumes). Le nœud lui-même est la terre du bac.

## Largeur (x) et profondeur (z) du bac, en mètres.
@export var size: Vector2 = Vector2(2.6, 1.1)

const HEIGHT: float = 0.28
const BOARD: float = 0.1
const DUG_IN: float = 0.5
const SOIL: Color = Color(0.5, 0.36, 0.27)
const WOOD: Color = Color(0.92, 0.7, 0.5)
const CABBAGE_LEAF: Texture2D = preload("res://assets/art/nature/feuille_chou_v1.png")
const CARROT_FROND: Texture2D = preload("res://assets/art/nature/fane_carotte_v1.png")
const CARROT: Color = Color(0.93, 0.56, 0.3)

## Les légumes posés sur la terre (choux et fanes), pour les tests et l'aperçu.
var vegetables: Array[MeshInstance3D] = []


func _ready() -> void:
	# Le nœud se pose au sol dans la scène (y = 0) ; il se remonte au centre du bac, ses parties sont
	# placées autour de ce centre.
	position.y += HEIGHT * 0.5
	var soil: BoxMesh = BoxMesh.new()
	soil.size = Vector3(size.x - BOARD, HEIGHT - 0.04, size.y - BOARD)
	mesh = soil
	set_surface_override_material(0, _paint(SOIL))
	_build_borders()
	_plant()
	_add_body()


func _paint(tint: Color) -> ShaderMaterial:
	var mat: ShaderMaterial = PaintedFace.material(PaintedFace.WALL)
	mat.set_shader_parameter(&"tint", tint)
	return mat


## Hauteur du dessus de la terre au-dessus du centre du bac (la terre est un peu sous le bord du bac).
func soil_top() -> float:
	return (HEIGHT - 0.04) * 0.5


func _build_borders() -> void:
	var wood: ShaderMaterial = _paint(WOOD)
	var boards: Array[Dictionary] = [
		{"name": "BorderFront", "size": Vector3(size.x, HEIGHT + DUG_IN, BOARD), "at": Vector3(0.0, 0.0, size.y * 0.5 - BOARD * 0.5)},
		{"name": "BorderBack", "size": Vector3(size.x, HEIGHT + DUG_IN, BOARD), "at": Vector3(0.0, 0.0, -size.y * 0.5 + BOARD * 0.5)},
		{"name": "BorderLeft", "size": Vector3(BOARD, HEIGHT + DUG_IN, size.y), "at": Vector3(-size.x * 0.5 + BOARD * 0.5, 0.0, 0.0)},
		{"name": "BorderRight", "size": Vector3(BOARD, HEIGHT + DUG_IN, size.y), "at": Vector3(size.x * 0.5 - BOARD * 0.5, 0.0, 0.0)},
	]
	for spec: Dictionary in boards:
		var box: BoxMesh = BoxMesh.new()
		box.size = spec["size"] as Vector3
		var board: MeshInstance3D = MeshInstance3D.new()
		board.name = String(spec["name"])
		board.mesh = box
		board.position = (spec["at"] as Vector3) + Vector3.DOWN * DUG_IN * 0.5
		board.set_surface_override_material(0, wood)
		add_child(board)


func _plant() -> void:
	var cabbage: ArrayMesh = LeafRosette.grown(LeafRosette.CABBAGE, CABBAGE_LEAF)
	var carrot_top: ArrayMesh = LeafRosette.grown(LeafRosette.CARROT_TOP, CARROT_FROND)
	var top: float = soil_top()
	var count: int = maxi(2, int((size.x - 0.4) / 0.5))
	for i: int in count:
		var x: float = -size.x * 0.5 + 0.35 + (size.x - 0.7) * float(i) / float(count - 1)
		_vegetable("Cabbage%d" % i, cabbage, Vector3(x, top, size.y * 0.2))
		_vegetable("CarrotTop%d" % i, carrot_top, Vector3(x, top + 0.05, -size.y * 0.2))
		add_child(_carrot_shoulder("Carrot%d" % i, Vector3(x, top + 0.03, -size.y * 0.2)))


func _carrot_shoulder(part_name: String, at: Vector3) -> MeshInstance3D:
	var shoulder: CylinderMesh = CylinderMesh.new()
	shoulder.top_radius = 0.06
	shoulder.bottom_radius = 0.04
	shoulder.height = 0.08
	var carrot: MeshInstance3D = MeshInstance3D.new()
	carrot.name = part_name
	carrot.mesh = shoulder
	carrot.position = at
	carrot.set_surface_override_material(0, _paint(CARROT))
	carrot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return carrot


func _vegetable(part_name: String, shape: Mesh, at: Vector3) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = shape
	part.position = at
	part.rotation.y = at.x * LeafRosette.GOLDEN_TURN * 3.0
	add_child(part)
	vegetables.append(part)


func _add_body() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(size.x, 0.8, size.y)
	shape.shape = box
	# 0,8 m de haut posé sur le sol (le centre du nœud est à HEIGHT / 2 du sol).
	shape.position = Vector3(0.0, 0.4 - HEIGHT * 0.5, 0.0)
	body.add_child(shape)
	add_child(body)
