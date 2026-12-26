class_name SquareScenery
extends Node3D
## Le décor en volume de la place du bureau de poste (#169, direction B) : tout ce qui n'est ni un
## bâtiment livrable, ni le facteur. Formes simples seulement (boîtes, prismes, cylindres, boules),
## posées en faces peintes (`PaintedFace`) teintées avec la palette du jeu, sans aucun texte.
##
## - `Streets` : cinq rues quittent la place entre les maisons, tout droit puis en tournant ; chaque
##   rue a un `Mouth` (repère à son embouchure) et des maisons de chaque côté ;
## - `Backdrop` : les toits du village au loin ;
## - `Horizon` : les collines du fond, qui ferment l'image ;
## - `Props` : le mobilier en modèles du kit Kenney (#224) : la fontaine (qui arrête le facteur), des
##   bancs, des lanternes, un étal et une charrette, des bacs à fleurs et des haies.
## Aucun de ces volumes n'est un `Building` : la carte du village ne lit que les lieux livrables.

## Abscisses des rues, dans les trouées de la rangée de façades (z = 0), et sens du virage (-1 : vers
## l'ouest, 1 : vers l'est).
const STREETS: Array[Dictionary] = [
	{"name": "StreetWest", "x": -17.2, "turn": -1.0},
	{"name": "StreetPost", "x": -8.4, "turn": -1.0},
	{"name": "StreetCenter", "x": 0.0, "turn": 1.0},
	{"name": "StreetHouses", "x": 8.5, "turn": 1.0},
	{"name": "StreetEast", "x": 17.2, "turn": 1.0},
]
const STREET_WIDTH: float = 3.0
## La rue part droit devant (vers le fond) sur cette longueur, puis tourne.
const STREET_STRAIGHT: float = 11.0
const STREET_BEND: float = 16.0
const STREET_TURN_DEGREES: float = 40.0
const STREET_RAISE: float = 0.03
## La fontaine, au milieu de la place : assez au fond pour ne pas barrer la ligne des portes, assez
## loin du bord sud pour qu'on puisse la contourner.
const FOUNTAIN_Z: float = 4.9
const FOUNTAIN_RADIUS: float = 1.0

## Le mobilier en modèles du kit Kenney (#224). Les bancs : x, z, cap (radians), échelle. Le banc du kit
## est une planche longue de 0,94 m posée le long de z : cap PI/2 la couche le long de x.
const BENCHES: Array[Vector4] = [
	Vector4(9.0, 2.7, PI * 0.5, 2.0),
	Vector4(-6.6, 6.5, PI * 0.5, 2.0),
	Vector4(16.0, 2.4, 0.0, 2.0),
]
## Les lanternes : le long du bord sud, et une de chaque côté de la fontaine.
const LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-15.5, 0.0, 6.8), Vector3(-9.4, 0.0, 6.8), Vector3(9.4, 0.0, 6.8), Vector3(15.5, 0.0, 6.8),
	Vector3(-2.7, 0.0, 6.2), Vector3(2.7, 0.0, 6.2),
]
## Le coin du marché, loin des chemins vers les portes : l'étal à l'est, la charrette à l'ouest.
const STALL_SPOT: Vector3 = Vector3(12.5, 0.0, 6.35)
const STALL_SCALE: float = 1.5
const CART_SPOT: Vector3 = Vector3(-16.0, 0.0, 6.2)
const CART_SCALE: float = 1.2
const STOOL_SPOTS: Array[Vector3] = [Vector3(10.7, 0.0, 6.5), Vector3(14.4, 0.0, 6.4)]
## Les bacs à fleurs, contre les façades de chaque côté d'une porte (poste à -13, maisons à -4, 4 et 13).
const FLOWER_BOX_SPOTS: Array[Vector3] = [
	Vector3(-14.7, 0.0, 0.4), Vector3(-11.3, 0.0, 0.4),
	Vector3(-5.4, 0.0, 0.3), Vector3(-2.6, 0.0, 0.3),
	Vector3(2.6, 0.0, 0.3), Vector3(5.4, 0.0, 0.3),
	Vector3(11.6, 0.0, 0.3), Vector3(14.4, 0.0, 0.3),
]
## Les haies, aux deux bouts de la place, juste derrière les bords : x, cap, z. Le modèle est mince le long
## de x et décalé de son origine : à l'ouest il s'ouvre vers l'est, à l'est (cap PI) vers l'ouest.
const HEDGE_SPOTS: Array[Vector3] = [
	Vector3(-18.9, 0.0, 1.0), Vector3(-18.9, 0.0, 2.6), Vector3(-18.9, 0.0, 4.2),
	Vector3(18.9, PI, 1.0), Vector3(18.9, PI, 2.6), Vector3(18.9, PI, 4.2),
]

## Collines du fond : position (x, z), rayon, hauteur du sommet.
const HILLS: Array[Vector4] = [
	Vector4(-84.0, -56.0, 22.0, 8.0),
	Vector4(-58.0, -54.0, 22.0, 8.0),
	Vector4(-34.0, -58.0, 20.0, 9.5),
	Vector4(-10.0, -56.0, 20.0, 7.5),
	Vector4(14.0, -60.0, 22.0, 9.0),
	Vector4(38.0, -56.0, 20.0, 8.5),
	Vector4(62.0, -54.0, 22.0, 8.0),
	Vector4(86.0, -58.0, 22.0, 9.0),
]

## La palette chaude des maisons du décor (#199), celle de la rangée de façades : crème ocré, rose
## terracotta, vert tilleul pâle, ocre soleil (jamais le beige-gris d'un carton). Ces teintes multiplient
## l'enduit de Gemini, déjà crème : claires, pour que les maisons du fond ne soient pas plus sombres que
## celles de devant.
const WARM_WALLS: Array[Color] = [
	Color(1.0, 0.9, 0.74),
	Color(1.0, 0.82, 0.76),
	Color(0.9, 0.96, 0.76),
	Color(1.0, 0.88, 0.66),
]
## Les toits : terracotta, terracotta sombre, terracotta brunie (sur les tuiles de Gemini, déjà terre cuite).
const WARM_ROOFS: Array[Color] = [Color(1.0, 0.78, 0.72), Color(0.95, 0.72, 0.66), Color(0.92, 0.7, 0.62)]
## Volets (tilleul, bleu rivière), bois des portes, vitres bleu-violet (la couleur des ombres).
const SHUTTERS: Array[Color] = [Color(0.6, 0.72, 0.5), Color(0.55, 0.68, 0.8)]
const DOOR_WOOD: Color = Color(0.55, 0.38, 0.27)
const WINDOW_GLASS: Color = Color(0.42, 0.45, 0.62)

var streets: Array[Node3D] = []
var mouths: Array[Marker3D] = []
var hills: Array[MeshInstance3D] = []
var backdrop_houses: Array[Node3D] = []
var fountain: StaticBody3D
var stall: StaticBody3D
var cart: StaticBody3D
var benches: Array[Node3D] = []
var lanterns: Array[Node3D] = []
var flower_boxes: Array[Node3D] = []
var hedges: Array[Node3D] = []
var _detail_materials: Dictionary = {}


func _ready() -> void:
	_build_streets()
	_build_backdrop()
	_build_horizon()
	_build_props()


func _holder(holder_name: String) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.name = holder_name
	add_child(holder)
	return holder


## Une face peinte teintée : la peinture de remplacement de la sorte, la teinte de la palette.
static func face(kind: StringName, tint: Color) -> ShaderMaterial:
	var material: ShaderMaterial = PaintedFace.material(kind)
	material.set_shader_parameter(&"tint", tint)
	return material


func _mesh(mesh: Mesh, material: Material, at: Vector3, shadow: bool = true) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.set_surface_override_material(0, material)
	if not shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## Une maison basse : boîte + toit en prisme (arête le long de la façade, comme `Building`), et sur la
## façade ce qui en fait une maison peinte (#199) : une porte de bois, des fenêtres à volets, une
## cheminée. L'origine est au pied du centre du mur de façade ; la façade regarde +z.
func make_house(width: float, depth: float, height: float, wall: Color, roof: Color, roof_height: float = 0.9) -> Node3D:
	var house: Node3D = Node3D.new()
	var walls: BoxMesh = BoxMesh.new()
	walls.size = Vector3(width, height, depth)
	var walls_node: MeshInstance3D = _mesh(walls, face(PaintedFace.WALL, wall), Vector3(0.0, height * 0.5, -depth * 0.5))
	walls_node.name = "Walls"
	house.add_child(walls_node)
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(depth + 0.4, roof_height, width + 0.6)
	var roof_node: MeshInstance3D = _mesh(prism, face(PaintedFace.ROOF, roof), Vector3(0.0, height + roof_height * 0.5, -depth * 0.5))
	roof_node.name = "Roof"
	roof_node.basis = Basis(Vector3.UP, PI * 0.5)
	house.add_child(roof_node)
	_paint_facade(house, width, height)
	# La cheminée sort du versant arrière, un peu au-dessus de l'arête.
	var chimney: MeshInstance3D = _detail("Chimney", Vector3(0.45, 1.2, 0.45), roof.lerp(Palette.SEPIA, 0.15), Vector3(width * 0.28, height + roof_height * 0.5 + 0.35, -depth * 0.5 - 0.4))
	chimney.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	house.add_child(chimney)
	return house


## La porte et les fenêtres de la façade (z = 0) : une porte à droite, une fenêtre à volets à gauche au
## rez-de-chaussée, et deux fenêtres à l'étage quand la maison est assez haute.
func _paint_facade(house: Node3D, width: float, height: float) -> void:
	house.add_child(_detail("Door", Vector3(0.8, 1.5, 0.08), DOOR_WOOD, Vector3(width * 0.25, 0.75, 0.02)))
	var shutter: Color = SHUTTERS[int(width * 10.0 + height * 10.0) % SHUTTERS.size()]
	var windows: Array[Vector2] = [Vector2(-width * 0.25, 1.45)]
	if height >= 3.4:
		windows.append(Vector2(-width * 0.25, height - 0.85))
		windows.append(Vector2(width * 0.25, height - 0.85))
	for i: int in windows.size():
		var at: Vector2 = windows[i]
		house.add_child(_detail("Window%d" % i, Vector3(0.6, 0.75, 0.06), WINDOW_GLASS, Vector3(at.x, at.y, 0.02)))
		for side: float in [-1.0, 1.0]:
			var shutter_name: String = "Shutter%d%s" % [i, "L" if side < 0.0 else "R"]
			house.add_child(_detail(shutter_name, Vector3(0.3, 0.75, 0.05), shutter, Vector3(at.x + side * 0.47, at.y, 0.03)))


## Un détail peint d'une maison (porte, fenêtre, volet, cheminée) : une petite boîte en face peinte. Un
## matériau par couleur, partagé par toutes les maisons du décor.
func _detail(part_name: String, size: Vector3, tint: Color, at: Vector3) -> MeshInstance3D:
	if not _detail_materials.has(tint):
		_detail_materials[tint] = face(PaintedFace.WALL, tint)
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var part: MeshInstance3D = _mesh(box, _detail_materials[tint] as Material, at, false)
	part.name = part_name
	return part


# --- Les rues -----------------------------------------------------------------------------------

func _build_streets() -> void:
	var holder: Node3D = _holder("Streets")
	# Les pavés de la place continuent dans les rues (#211) : même sol lavé. Une teinte ocre à part en
	# faisait des dalles rouge-brun posées devant les maisons.
	var paving: ShaderMaterial = PaintedFace.washed_ground()
	for i: int in STREETS.size():
		var spec: Dictionary = STREETS[i]
		var x: float = float(spec["x"])
		var turn: float = float(spec["turn"])
		var street: Node3D = Node3D.new()
		street.name = String(spec["name"])
		street.position = Vector3(x, 0.0, 0.0)
		holder.add_child(street)
		streets.append(street)
		var mouth: Marker3D = Marker3D.new()
		mouth.name = "Mouth"
		mouth.position = Vector3(0.0, 0.1, -0.6)
		street.add_child(mouth)
		mouths.append(mouth)
		# Le tronçon droit, qui sort de la place entre deux maisons.
		var straight: BoxMesh = BoxMesh.new()
		straight.size = Vector3(STREET_WIDTH, 0.04, STREET_STRAIGHT)
		var straight_node: MeshInstance3D = _mesh(straight, paving, Vector3(0.0, STREET_RAISE, -STREET_STRAIGHT * 0.5), false)
		straight_node.name = "Straight"
		street.add_child(straight_node)
		# Le virage : le tronçon suivant tourne et disparaît derrière les toits.
		var bend: BoxMesh = BoxMesh.new()
		bend.size = Vector3(STREET_WIDTH, 0.04, STREET_BEND)
		var yaw: float = deg_to_rad(STREET_TURN_DEGREES) * -turn
		var bend_basis: Basis = Basis(Vector3.UP, yaw)
		var bend_node: MeshInstance3D = _mesh(bend, paving, Vector3(0.0, STREET_RAISE, -STREET_STRAIGHT) + bend_basis * Vector3(0.0, 0.0, -STREET_BEND * 0.5), false)
		bend_node.name = "Bend"
		bend_node.basis = bend_basis
		street.add_child(bend_node)
		_line_street_with_houses(street, i)


## Une maison de chaque côté du tronçon droit, la façade tournée vers la rue.
func _line_street_with_houses(street: Node3D, index: int) -> void:
	for side: int in 2:
		var side_sign: float = -1.0 if side == 0 else 1.0
		var width: float = 3.4 + 0.5 * float((index + side) % 3)
		var height: float = 2.6 + 0.5 * float((index * 2 + side) % 3)
		var house: Node3D = make_house(width, 2.3, height, WARM_WALLS[(index + side * 2) % WARM_WALLS.size()], WARM_ROOFS[(index + side) % WARM_ROOFS.size()], 1.0)
		house.name = "House%s" % ("West" if side == 0 else "East")
		# La façade (+z) doit regarder la rue : la maison de l'ouest tourne vers l'est, et inversement.
		house.rotation.y = -side_sign * PI * 0.5
		house.position = Vector3(side_sign * (STREET_WIDTH * 0.5 + 0.2), 0.0, -8.0 - 0.5 * float(side))
		street.add_child(house)
		backdrop_houses.append(house)


# --- Les toits du village, au loin ---------------------------------------------------------------

func _build_backdrop() -> void:
	var holder: Node3D = _holder("Backdrop")
	for i: int in 13:
		var x: float = -48.0 + 8.0 * float(i)
		var house: Node3D = make_house(4.0 + float(i % 3), 3.4, 3.4 + 0.8 * float((i * 5) % 4), WARM_WALLS[(i + 1) % WARM_WALLS.size()], WARM_ROOFS[i % WARM_ROOFS.size()], 1.3)
		house.name = "Roofs%d" % i
		house.position = Vector3(x + 1.5 * float(i % 2), 0.0, -30.0 - 3.0 * float(i % 3))
		house.rotation.y = 0.18 * float((i % 5) - 2)
		holder.add_child(house)
		backdrop_houses.append(house)


# --- L'horizon -----------------------------------------------------------------------------------

func _build_horizon() -> void:
	var holder: Node3D = _holder("Horizon")
	for i: int in HILLS.size():
		var spec: Vector4 = HILLS[i]
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		var tint: Color = Palette.LINDEN.darkened(0.12 + 0.05 * float(i % 3)).lerp(Palette.RIVER_BLUE, 0.25)
		var hill: MeshInstance3D = _mesh(ball, face(PaintedFace.FOLIAGE, tint), Vector3(spec.x, 0.0, spec.y), false)
		hill.name = "Hill%d" % i
		# Une calotte : large, basse, son pied enfoncé dans le sol.
		hill.scale = Vector3(spec.z, spec.w, spec.z * 0.6)
		holder.add_child(hill)
		hills.append(hill)


# --- Les accessoires -----------------------------------------------------------------------------

func _build_props() -> void:
	var holder: Node3D = _holder("Props")
	fountain = _make_fountain()
	fountain.position = Vector3(0.0, 0.0, FOUNTAIN_Z)
	holder.add_child(fountain)
	_build_benches(holder)
	_build_lanterns(holder)
	_build_market(holder)
	_build_flower_boxes(holder)
	_build_hedges(holder)


## Un groupe nommé de modèles du kit, rangé sous `holder`.
func _group(holder: Node3D, group_name: String) -> Node3D:
	var group: Node3D = Node3D.new()
	group.name = group_name
	holder.add_child(group)
	return group


## La fontaine du kit (#224) : sa vasque ronde à jet d'eau, de deux mètres de large, au milieu de la place.
## Un corps bas arrête le facteur (il ne cache jamais sa tête) : c'est le seul obstacle plein de la place,
## avec l'étal et la charrette en bord de place.
func _make_fountain() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Fountain"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cylinder_shape: CylinderShape3D = CylinderShape3D.new()
	cylinder_shape.radius = FOUNTAIN_RADIUS
	cylinder_shape.height = 0.7
	shape.shape = cylinder_shape
	shape.position = Vector3(0.0, 0.35, 0.0)
	body.add_child(shape)
	body.add_child(KitModel.place("fountain-round-detail", Vector3.ZERO, 0.0, FOUNTAIN_RADIUS))
	return body


## Des bancs du kit (#224), sans corps : on passe devant. Le banc d'origine reste là où il était.
func _build_benches(holder: Node3D) -> void:
	var group: Node3D = _group(holder, "Benches")
	for i: int in BENCHES.size():
		var spec: Vector4 = BENCHES[i]
		var bench: Node3D = KitModel.place("stall-bench", Vector3(spec.x, 0.0, spec.y), spec.z, spec.w)
		bench.name = "Bench" if i == 0 else "Bench%d" % i
		group.add_child(bench)
		benches.append(bench)


## Des lanternes du kit le long du bord sud et près de la fontaine (#224).
func _build_lanterns(holder: Node3D) -> void:
	var group: Node3D = _group(holder, "Lanterns")
	for i: int in LANTERN_SPOTS.size():
		var lantern: Node3D = KitModel.place("lantern", LANTERN_SPOTS[i], 0.0, 1.3)
		lantern.name = "Lantern%d" % i
		group.add_child(lantern)
		lanterns.append(lantern)


## Le coin du marché (#224) : un étal à auvent et une charrette, en bord de place, chacun avec un corps
## réduit à son pied (le facteur les contourne) ; deux tabourets et des caisses les accompagnent.
func _build_market(holder: Node3D) -> void:
	var group: Node3D = _group(holder, "Market")
	stall = _solid(KitModel.place("stall-red", STALL_SPOT, PI, STALL_SCALE), Vector3(1.2, 1.0, 1.2) * STALL_SCALE * 0.9)
	stall.name = "Stall"
	group.add_child(stall)
	cart = _solid(KitModel.place("cart-high", CART_SPOT, -0.5, CART_SCALE), Vector3(1.0, 1.0, 1.5) * CART_SCALE * 0.9)
	cart.name = "Cart"
	group.add_child(cart)
	for i: int in STOOL_SPOTS.size():
		var stool: Node3D = KitModel.place("stall-stool", STOOL_SPOTS[i], 0.7 * float(i), 1.8)
		stool.name = "Stool%d" % i
		group.add_child(stool)


## Un modèle du kit dans un corps plein de la boîte `size` (centrée sur son pied), pour qu'on le contourne.
func _solid(model: Node3D, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = model.position
	body.rotation.y = model.rotation.y
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	body.add_child(model)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(shape)
	return body


## Les bacs à fleurs (#224). Le kit n'en a pas : un bac est une demi-caisse de bois du kit, remplie de
## deux brins de haie du kit, qui font le feuillage ; posé contre la façade, de chaque côté d'une porte.
func _build_flower_boxes(holder: Node3D) -> void:
	var group: Node3D = _group(holder, "FlowerBoxes")
	for i: int in FLOWER_BOX_SPOTS.size():
		var spot: Vector3 = FLOWER_BOX_SPOTS[i]
		var box: Node3D = Node3D.new()
		box.name = "FlowerBox%d" % i
		box.position = spot
		var crate: Node3D = KitModel.place("wall-wood-block-half", Vector3.ZERO, 0.0, 1.0)
		crate.scale = Vector3(0.9, 0.7, 0.4)
		box.add_child(crate)
		for j: int in 2:
			var leaves: Node3D = KitModel.place("hedge-large", Vector3(-0.22 + 0.44 * float(j), 0.35, 0.0), PI * 0.5, 0.6)
			leaves.name = "Leaves%d" % j
			box.add_child(leaves)
		group.add_child(box)
		flower_boxes.append(box)


## Les haies du kit (#224) qui ferment les deux bouts de la place, derrière le bord que le facteur ne passe pas.
func _build_hedges(holder: Node3D) -> void:
	var group: Node3D = _group(holder, "Hedges")
	for i: int in HEDGE_SPOTS.size():
		var spec: Vector3 = HEDGE_SPOTS[i]
		var hedge: Node3D = KitModel.place("hedge-large", Vector3(spec.x, 0.0, spec.z), spec.y, 1.6)
		hedge.name = "Hedge%d" % i
		group.add_child(hedge)
		hedges.append(hedge)
