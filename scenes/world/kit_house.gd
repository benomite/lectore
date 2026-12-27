class_name KitHouse
extends Building
## Une maison assemblée avec les modules du kit Fantasy Town de Kenney (CC0, `assets/models/kenney_fantasy_town/`),
## à la place des boîtes et prismes faits en code de `Building` (#223, epic #214).
##
## Le kit est en cellules de 1 × 1 × 1. La maison occupe `width` cellules en x et `depth` en z, comme `Building` :
## la façade est le plan z = 0 (face à +z), le volume va vers -z, `Door` est devant la vraie porte. Les murs sont
## des dalles de 0,1 d'épaisseur (un mur par cellule et par face), le toit a deux versants avec avant-toit.
##
## Contrat de `Building` gardé : `door()` rend le `Marker3D` devant la porte, `Shape` couvre l'empreinte.

enum Wall { STONE, WOOD, PLASTER }

const KIT_DIR: String = "res://assets/models/kenney_fantasy_town/"
## Teinte (multipliée à la palette du kit) selon le mur : le kit n'a pas d'enduit, on teinte la pierre.
const WALL_TINTS: Dictionary = {
	Wall.STONE: Color.WHITE,
	Wall.WOOD: Color.WHITE,
	Wall.PLASTER: Color(1.0, 0.93, 0.8),
}
## Les modules par sorte de mur : plein, porte, fenêtre à volets.
const WALL_MODELS: Dictionary = {
	Wall.STONE: {"plain": "wall", "door": "wall-door", "window": "wall-window-shutters"},
	Wall.WOOD: {"plain": "wall-wood", "door": "wall-wood-door", "window": "wall-wood-window-shutters"},
	Wall.PLASTER: {"plain": "wall", "door": "wall-door", "window": "wall-window-shutters"},
}
## Les toits : `run` (profondeur d'un versant de 1 cellule, avant-toit compris), `eave` (débord de l'avant-toit
## sous le bord de la cellule), `top` (hauteur de l'arête) et `slope` (pente), mesurés sur les modèles du kit.
## Le versant a son bas côté -x et son arête côté +x dans le modèle.
const ROOFS: Dictionary = {
	"roof": {"run": 1.067, "eave": 0.067, "top": 0.626, "slope": 0.6},
	"roof-high": {"run": 1.0707, "eave": 0.0707, "top": 1.1407, "slope": 1.0985},
}
const BALCONY_MODEL: String = "balcony-wall-fence"
const CHIMNEY_MODEL: String = "chimney"
## Les modules sont dessinés avec l'extérieur du mur côté +x : lacet qui l'amène vers chaque face.
const FRONT_YAW: float = -PI * 0.5
const BACK_YAW: float = PI * 0.5
const LEFT_YAW: float = PI
const RIGHT_YAW: float = 0.0
## La chaussée devant la porte : où le facteur se présente.
const DOOR_STANDOFF: float = 1.0

@export_range(1, 8) var width: int = 3:
	set(value):
		width = value
		_rebuild()
@export_range(1, 8) var depth: int = 2:
	set(value):
		depth = value
		_rebuild()
@export_range(1, 4) var floors: int = 2:
	set(value):
		floors = value
		_rebuild()
@export var wall: Wall = Wall.PLASTER:
	set(value):
		wall = value
		_rebuild()
## `roof` (pente douce) ou `roof-high` (pente raide) : une clé de `ROOFS`.
@export var roof_model: String = "roof":
	set(value):
		roof_model = value
		_rebuild()
@export var roof_color: Color = Color.WHITE:
	set(value):
		roof_color = value
		_rebuild()
## La colonne de la porte, de 0 (à gauche, vu de face) à `width - 1`.
@export var door_column: int = 1:
	set(value):
		door_column = value
		_rebuild()
@export var chimney: bool = false:
	set(value):
		chimney = value
		_rebuild()
## Un balcon à l'étage, au-dessus de la porte (sans effet d'un seul étage).
@export var balcony: bool = false:
	set(value):
		balcony = value
		_rebuild()

var _model: Node3D
var _door_opening: Node3D


func _ready() -> void:
	_rebuild()


## La cellule de la porte (le module « porte » du mur de façade) : `door()` se tient juste devant.
func door_opening() -> Node3D:
	return _door_opening


func door() -> Marker3D:
	return get_node_or_null("Door") as Marker3D


## Le toit n'est plus un volume peint : les matériaux du kit servent tels quels (ci-dessous).
func _paint() -> void:
	pass


func _paint_volume() -> void:
	pass


## Les aquarelles du kit déjà faites, une par couple (famille, teinte) : toutes les maisons les partagent,
## ce qui garde le nombre de matériaux (et de changements d'état de la carte) bas.
static var _watercolors: Dictionary = {}


## Le matériau aquarelle (`KitPainter`) d'une famille, à une teinte près (#227).
static func watercolor(family: StringName, tint: Color) -> ShaderMaterial:
	var key: String = "%s/%s" % [family, tint]
	if not _watercolors.has(key):
		var mat: ShaderMaterial = KitPainter.material(family)
		mat.set_shader_parameter(&"tint", (mat.get_shader_parameter(&"tint") as Color) * tint)
		_watercolors[key] = mat
	return _watercolors[key] as ShaderMaterial


## L'UNIQUE endroit où les matériaux sont posés sur les modules : l'aquarelle du kit (#222, #227) de la
## famille du module (`family`), multipliée par une teinte. Jamais la palette plate du kit.
static func apply_material(node: Node, tint: Color, family: StringName = KitPainter.STONE_WALL) -> void:
	if node is MeshInstance3D:
		var mesh_node: MeshInstance3D = node as MeshInstance3D
		if mesh_node.mesh != null:
			for surface: int in mesh_node.mesh.get_surface_count():
				mesh_node.set_surface_override_material(surface, watercolor(family, tint))
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child: Node in node.get_children():
		apply_material(child, tint, family)


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _model != null:
		remove_child(_model)
		_model.queue_free()
	_model = Node3D.new()
	_model.name = "Model"
	# Les modules gardent leur palette (pas de face peinte) : le repère le dit aux contrôles du monde.
	_model.set_meta(KitModel.META, true)
	add_child(_model)
	_door_opening = null
	_build_walls()
	_build_roof()
	if chimney:
		_build_chimney()
	_place_door()
	_place_shape()


## Le centre de la cellule (colonne i, rangée j vers l'arrière) au sol.
func _cell(i: int, j: int) -> Vector3:
	return Vector3(-width * 0.5 + i + 0.5, 0.0, -(j + 0.5))


## La colonne de la porte, ramenée dans la façade.
func _door_col() -> int:
	return clampi(door_column, 0, width - 1)


func _piece(model: String, at: Vector3, yaw: float, tint: Color, parent: Node3D = null) -> Node3D:
	var scene: PackedScene = load(KIT_DIR + model + ".glb") as PackedScene
	var node: Node3D = scene.instantiate() as Node3D
	node.set_meta(&"kit", model)
	node.position = at
	node.rotation.y = yaw
	(parent if parent != null else _model).add_child(node)
	apply_material(node, tint, KitPainter.family_for(model))
	return node


func _build_walls() -> void:
	var models: Dictionary = WALL_MODELS[wall]
	var tint: Color = WALL_TINTS[wall]
	for floor_index: int in floors:
		for i: int in width:
			var at: Vector3 = _cell(i, 0) + Vector3(0.0, floor_index, 0.0)
			if floor_index == 0 and i == _door_col():
				_door_opening = _piece(models["door"], at, FRONT_YAW, tint)
			elif floor_index == 1 and balcony and i == _door_col():
				_piece(BALCONY_MODEL, at, FRONT_YAW, tint)
			else:
				_piece(models["window"], at, FRONT_YAW, tint)
			_piece(models["window"] if i % 2 == 0 else models["plain"], _cell(i, depth - 1) + Vector3(0.0, floor_index, 0.0), BACK_YAW, tint)
		for j: int in depth:
			var kind_left: String = models["window"] if j % 2 == 0 else models["plain"]
			_piece(kind_left, _cell(0, j) + Vector3(0.0, floor_index, 0.0), LEFT_YAW, tint)
			_piece(kind_left, _cell(width - 1, j) + Vector3(0.0, floor_index, 0.0), RIGHT_YAW, tint)


## Deux versants se rejoignant à l'arête (au milieu de la profondeur) ; chaque versant est étiré (x, y) pour
## couvrir la moitié de la profondeur sans changer sa pente. Les pignons sont fermés par un prisme au ton du mur.
func _build_roof() -> void:
	var spec: Dictionary = ROOFS.get(roof_model, ROOFS["roof"])
	var half: float = depth * 0.5
	var eave_y: float = float(floors)
	var front_z: float = -half * 0.5
	var back_z: float = -half * 1.5
	for i: int in width:
		var x: float = _cell(i, 0).x
		for slope: Array in [[front_z, PI * 0.5], [back_z, -PI * 0.5]]:
			var piece: Node3D = _piece(roof_model, Vector3(x, eave_y, slope[0] as float), slope[1] as float, roof_color)
			piece.scale = Vector3(half, half, 1.0)
	var rise: float = (spec["top"] as float) * half
	for side: float in [-1.0, 1.0]:
		var prism_mesh: PrismMesh = PrismMesh.new()
		prism_mesh.size = Vector3(depth, rise * 0.9, 0.1)
		var gable: MeshInstance3D = MeshInstance3D.new()
		gable.name = "Gable"
		gable.mesh = prism_mesh
		gable.position = Vector3(side * (width * 0.5 - 0.05), eave_y + rise * 0.45, -half)
		gable.rotation.y = PI * 0.5
		# Le pignon est peint comme le mur de la maison (bois ou pierre), pas d'un aplat.
		var gable_family: StringName = KitPainter.WOOD_WALL if wall == Wall.WOOD else KitPainter.STONE_WALL
		gable.set_surface_override_material(0, watercolor(gable_family, WALL_TINTS[wall] as Color))
		_model.add_child(gable)


## La cheminée sort du versant arrière, juste derrière l'arête.
func _build_chimney() -> void:
	var spec: Dictionary = ROOFS.get(roof_model, ROOFS["roof"])
	var half: float = depth * 0.5
	var behind: float = 0.35
	var roof_y: float = floors + (spec["top"] as float) * half - (spec["slope"] as float) * behind
	var x: float = _cell(width - 1, 0).x - 0.25 if width > 1 else _cell(0, 0).x
	# Le module est décentré (x de 0,21 à 0,43 du centre) : on le recentre.
	var node: Node3D = _piece(CHIMNEY_MODEL, Vector3(x - 0.32, roof_y - 0.15, -half - behind), 0.0, Color.WHITE)
	node.name = "Chimney"
	node.scale = Vector3(1.0, 1.3, 1.0)


func _place_door() -> void:
	var marker: Marker3D = door()
	if marker == null:
		marker = Marker3D.new()
		marker.name = "Door"
		add_child(marker)
	marker.position = Vector3(_cell(_door_col(), 0).x, 0.0, DOOR_STANDOFF)


## La collision couvre l'empreinte de la maison (murs, étages, toit).
func _place_shape() -> void:
	var shape_node: CollisionShape3D = get_node_or_null("Shape") as CollisionShape3D
	if shape_node == null:
		shape_node = CollisionShape3D.new()
		shape_node.name = "Shape"
		add_child(shape_node)
	var spec: Dictionary = ROOFS.get(roof_model, ROOFS["roof"])
	var height: float = floors + (spec["top"] as float) * depth * 0.5
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width, height, depth)
	shape_node.shape = box
	shape_node.position = Vector3(0.0, height * 0.5, -depth * 0.5)
