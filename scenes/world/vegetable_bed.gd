class_name VegetableBed
extends MeshInstance3D
## Un carré de légumes de la place (#199) : un bac de bois surélevé, rempli de terre, avec des rangs de
## choux et de fanes de carottes qui dépassent. Tout en faces peintes (`PaintedFace`), sans lettres. Le
## bac arrête le facteur (il ne marche pas dans les légumes). Le nœud lui-même est la terre du bac.

## Largeur (x) et profondeur (z) du bac, en mètres.
@export var size: Vector2 = Vector2(2.6, 1.1)

const HEIGHT: float = 0.28
const BOARD: float = 0.1
const SOIL: Color = Color(0.5, 0.36, 0.27)
const WOOD: Color = Color(0.62, 0.45, 0.3)
const CABBAGE: Color = Color(0.62, 0.77, 0.45)
const CARROT_TOP: Color = Color(0.5, 0.7, 0.38)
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
		{"name": "BorderFront", "size": Vector3(size.x, HEIGHT, BOARD), "at": Vector3(0.0, 0.0, size.y * 0.5 - BOARD * 0.5)},
		{"name": "BorderBack", "size": Vector3(size.x, HEIGHT, BOARD), "at": Vector3(0.0, 0.0, -size.y * 0.5 + BOARD * 0.5)},
		{"name": "BorderLeft", "size": Vector3(BOARD, HEIGHT, size.y), "at": Vector3(-size.x * 0.5 + BOARD * 0.5, 0.0, 0.0)},
		{"name": "BorderRight", "size": Vector3(BOARD, HEIGHT, size.y), "at": Vector3(size.x * 0.5 - BOARD * 0.5, 0.0, 0.0)},
	]
	for spec: Dictionary in boards:
		var box: BoxMesh = BoxMesh.new()
		box.size = spec["size"] as Vector3
		var board: MeshInstance3D = MeshInstance3D.new()
		board.name = String(spec["name"])
		board.mesh = box
		board.position = spec["at"] as Vector3
		board.set_surface_override_material(0, wood)
		add_child(board)


## Deux rangs : des choux devant, des fanes de carottes (et le haut orange des carottes) derrière.
func _plant() -> void:
	var cabbage: ShaderMaterial = _paint(CABBAGE)
	var leaves: ShaderMaterial = _paint(CARROT_TOP)
	var carrot: ShaderMaterial = _paint(CARROT)
	var top: float = soil_top()
	var count: int = maxi(2, int((size.x - 0.4) / 0.5))
	for i: int in count:
		var x: float = -size.x * 0.5 + 0.35 + (size.x - 0.7) * float(i) / float(count - 1)
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.2
		ball.height = 0.34
		_vegetable("Cabbage%d" % i, ball, cabbage, Vector3(x, top + 0.14, size.y * 0.2))
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.16
		cone.bottom_radius = 0.02
		cone.height = 0.4
		_vegetable("CarrotTop%d" % i, cone, leaves, Vector3(x, top + 0.22, -size.y * 0.2))
		var shoulder: CylinderMesh = CylinderMesh.new()
		shoulder.top_radius = 0.06
		shoulder.bottom_radius = 0.04
		shoulder.height = 0.08
		var stub: MeshInstance3D = MeshInstance3D.new()
		stub.name = "Carrot%d" % i
		stub.mesh = shoulder
		stub.position = Vector3(x, top + 0.03, -size.y * 0.2)
		stub.set_surface_override_material(0, carrot)
		stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stub)


func _vegetable(part_name: String, shape: Mesh, mat: ShaderMaterial, at: Vector3) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = shape
	part.position = at
	part.set_surface_override_material(0, mat)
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
