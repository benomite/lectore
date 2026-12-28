class_name SquareScenery
extends Node3D
## Le décor en volume de la place du bureau de poste (#169, direction B) : tout ce qui n'est ni un
## bâtiment livrable, ni le facteur. Les rues et les maisons sont assemblées avec les modules du kit
## Kenney Fantasy Town (#223, #226), peints à l'aquarelle (`KitPainter`, #222) ; la fontaine, le banc et
## les collines restent des formes simples en faces peintes (`PaintedFace`). Aucun texte.
##
## - `Streets` : les rues et les sentiers du village (la place au centre, des rues dans quatre directions) ;
##   chacun est fait de dalles de chaussée et de trottoirs bordés du kit et a un `Mouth` (repère à son
##   départ) ; les maisons du décor (`RoadsideHouses`) bordent les rues et la place ;
## - `Fields` : les champs et les prés des bords du village, en sillons peints ;
## - `Backdrop` : deux rangées de maisons du kit au loin, au nord ;
## - `Horizon` : les collines du fond, qui ferment l'image ;
## - `Props` : le mobilier en modèles du kit Kenney (#224) : la fontaine (qui arrête le facteur), des
##   bancs, des lanternes, un étal et une charrette, des bacs à fleurs adossés aux façades et des haies.
## Aucun de ces volumes n'est un `Building` : la carte du village ne lit que les lieux livrables.

## Les rues du village, du bord de la place vers les bords du village : une rue part de `from` et va tout
## droit jusqu'à `to`. La place est au centre ; rue de l'ouest (boulangerie, bibliothèque), rue de l'est
## (atelier, pont, moulin), rue du sud (croisement des jardins et de la ferme, puis l'étang), et deux
## sentiers vers des coins cachés (derrière les maisons de l'ouest, le long de la rivière).
const STREETS: Array[Dictionary] = [
	{"name": "StreetWest", "from": Vector2(-10.0, 0.0), "to": Vector2(-36.0, 0.0)},
	{"name": "StreetEast", "from": Vector2(10.0, 0.0), "to": Vector2(35.5, 0.0)},
	{"name": "StreetSouth", "from": Vector2(0.0, 7.0), "to": Vector2(0.0, 22.0)},
	{"name": "StreetGardens", "from": Vector2(-17.0, 14.0), "to": Vector2(17.0, 14.0)},
	{"name": "PathLibrary", "from": Vector2(-22.5, -1.5), "to": Vector2(-22.5, -17.0)},
	{"name": "PathRiver", "from": Vector2(33.5, -1.5), "to": Vector2(33.5, -16.0)},
	{"name": "PathShore", "from": Vector2(41.3, -1.5), "to": Vector2(41.3, -16.0)},
]
const STREET_WIDTH: float = 3.0
## La fontaine, au milieu de la place.
const FOUNTAIN_POSITION: Vector3 = Vector3(0.0, 0.0, 0.0)
const FOUNTAIN_RADIUS: float = 1.0

## Les maisons du décor, le long des rues et sur le pourtour de la place : x, z de leur façade, cap
## (radians : 0 regarde le sud, PI le nord, PI/2 l'est, -PI/2 l'ouest), rang du modèle dans `STREET_HOUSE_MODELS`.
## Elles se rangent toutes hors des bâtiments livrables et hors de la chaussée ; les deux qui bordent le chemin de
## la rue du sud sont les maisons étroites (à colombages), pour laisser passer le facteur.
const ROADSIDE_HOUSES: Array[Vector4] = [
	Vector4(-8.6, -7.8, 0.0, 0.0), Vector4(8.6, -7.8, 0.0, 2.0),
	Vector4(-31.0, -1.7, 0.0, 1.0), Vector4(24.0, -1.7, 0.0, 0.0), Vector4(28.5, -1.7, 0.0, 2.0),
	Vector4(-1.7, 18.0, PI * 0.5, 1.0), Vector4(1.7, 18.0, -PI * 0.5, 2.0),
	Vector4(-21.0, 11.8, 0.0, 2.0), Vector4(-6.5, 11.8, 0.0, 1.0), Vector4(6.5, 11.8, 0.0, 1.0), Vector4(21.0, 11.8, 0.0, 0.0),
]
## Une maison du décor est pleine, comme un bâtiment livrable : on la contourne, et la caméra se lève quand
## elle cache le facteur. Hauteur de son corps (m).
const ROADSIDE_BODY_HEIGHT: float = 4.0

## Le mobilier en modèles du kit Kenney (#224), rangé sur le pourtour de la place et dans les coins du village,
## jamais sur une rue ni devant une porte.
## Les bancs : x, z, cap (radians), échelle. Le banc du kit est une planche longue de 0,94 m posée le long
## de z : cap PI/2 la couche le long de x.
const BENCHES: Array[Vector4] = [
	Vector4(7.0, -5.6, PI * 0.5, 2.0),
	Vector4(-7.0, -5.6, PI * 0.5, 2.0),
	Vector4(31.0, -13.0, 0.0, 2.0),
	Vector4(-22.5, -16.0, PI * 0.5, 2.0),
]
## Les lanternes de la place : six lampadaires sur son bord sud, de part et d'autre de la rue du sud (la fête y
## accroche ses guirlandes).
const LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-8.5, 0.0, 6.6), Vector3(-5.1, 0.0, 6.6), Vector3(-1.7, 0.0, 6.6),
	Vector3(1.7, 0.0, 6.6), Vector3(5.1, 0.0, 6.6), Vector3(8.5, 0.0, 6.6),
]
## Les lanternes des rues et du pont.
const ROAD_LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-14.0, 0.0, 1.9), Vector3(-27.0, 0.0, -1.9), Vector3(14.0, 0.0, 1.9), Vector3(35.2, 0.0, 2.2),
	Vector3(40.8, 0.0, -2.2), Vector3(-2.1, 0.0, 14.0), Vector3(2.1, 0.0, 20.0),
]
## Le coin du marché, au sud-est de la place, loin des chemins vers les portes ; la charrette au sud-ouest.
const STALL_SPOT: Vector3 = Vector3(7.0, 0.0, 6.3)
const STALL_SCALE: float = 1.5
const CART_SPOT: Vector3 = Vector3(-7.0, 0.0, 6.3)
const CART_SCALE: float = 1.2
const STOOL_SPOTS: Array[Vector3] = [Vector3(5.2, 0.0, 6.0), Vector3(8.9, 0.0, 5.6)]
## Les bacs à fleurs, adossés aux bouts de façade nus des bâtiments (#249 : les modèles du bureau de poste et
## des maisons ont leurs propres perrons, pots et terrasses) : x, z, largeur. Le dos du bac touche le mur.
const FLOWER_BOXES: Array[Vector3] = [
	Vector3(-0.05, -9.77, 0.6), Vector3(0.8, -9.78, 0.6),
	Vector3(-16.1, -4.71, 1.04),
]
## La largeur d'un bac au naturel : la caisse et ses deux brins de haie.
const FLOWER_BOX_WIDTH: float = 1.04
## Les haies, aux deux bouts de la rue de l'ouest et de la rue du moulin, juste derrière les bords : x, cap, z.
## Le modèle est mince le long de x et décalé de son origine : à l'ouest il s'ouvre vers l'est, à l'est
## (cap PI) vers l'ouest.
const HEDGE_SPOTS: Array[Vector3] = [
	Vector3(-37.9, 0.0, -1.6), Vector3(-37.9, 0.0, 0.0), Vector3(-37.9, 0.0, 1.6),
	Vector3(43.9, PI, -1.6), Vector3(43.9, PI, 0.0), Vector3(43.9, PI, 1.6),
]

## Les champs et les prés sur les bords du village : le rectangle (x, z, largeur, profondeur), le nombre de
## sillons et les deux teintes qui alternent d'un sillon à l'autre.
const FIELD_RIDGE_HEIGHT: float = 0.4
const FIELD_ROW_GAP: float = 0.92
const FIELDS: Array[Dictionary] = [
	{"name": "WheatField", "rect": Rect2(20.0, 18.0, 14.0, 10.0), "rows": 5, "tints": [Color(0.96, 0.82, 0.44), Color(0.88, 0.72, 0.36)]},
	{"name": "ShoreField", "rect": Rect2(39.8, 6.0, 3.4, 22.0), "rows": 6, "tints": [Color(0.78, 0.88, 0.5), Color(0.68, 0.8, 0.42)]},
	{"name": "WestMeadow", "rect": Rect2(-35.0, 17.0, 12.0, 11.0), "rows": 4, "tints": [Color(0.74, 0.88, 0.52), Color(0.66, 0.82, 0.46)]},
	{"name": "NorthMeadow", "rect": Rect2(6.0, -21.5, 18.0, 7.0), "rows": 4, "tints": [Color(0.72, 0.86, 0.5), Color(0.82, 0.9, 0.58)]},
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
## la peinture des murs du kit, déjà colorée : claires, pour que les maisons du fond ne soient pas plus
## sombres que celles de devant.
const WARM_WALLS: Array[Color] = [
	Color(1.0, 0.9, 0.74),
	Color(1.0, 0.82, 0.76),
	Color(0.9, 0.96, 0.76),
	Color(1.0, 0.88, 0.66),
]
## Les toits : terracotta, terracotta sombre, terracotta brunie (sur les tuiles peintes, déjà terre cuite).
const WARM_ROOFS: Array[Color] = [Color(1.0, 0.78, 0.72), Color(0.95, 0.72, 0.66), Color(0.92, 0.7, 0.62)]

## Le kit Kenney : les rues et les maisons du décor en sont faites.
const KIT_DIR: String = "res://assets/models/kenney_fantasy_town/"
const HOUSE_SCENE: PackedScene = preload("res://scenes/world/kit_house.tscn")
const STREET_HOUSE_MODELS: Array[PackedScene] = [
	preload("res://assets/models/meshy/maison_pierre_rosier.glb"),
	preload("res://assets/models/meshy/maison_colombages.glb"),
	preload("res://assets/models/meshy/maison_tourelle.glb"),
]
const STREET_HOUSE_HEIGHTS: Array[float] = [4.4, 4.4, 3.7]
const STREET_HOUSE_SCALES: Array[float] = [1.0, 0.94, 1.04, 0.97, 1.02]
## Les modules de rue : la chaussée (1 × 1) et le trottoir bordé (1 × 1, un cran plus haut).
const ROAD_TILE: String = "road"
const CURB_TILE: String = "road-curb"
## La rue fait `STREET_WIDTH` de large : deux dalles de chaussée au milieu, un trottoir de chaque côté.
const ROAD_COLUMNS: Array[float] = [-0.5, 0.5]
const CURB_COLUMNS: Array[float] = [-1.0, 1.0]
## Les rangées de maisons du fond : profondeur (z) de la rangée, premier x, pas, nombre, échelle des maisons.
const BACK_ROWS: Array[Dictionary] = [
	{"name": "Roofs", "z": -32.0, "x": -48.0, "step": 8.0, "count": 13, "scale": 1.3},
	{"name": "Rear", "z": -39.0, "x": -44.0, "step": 11.0, "count": 9, "scale": 1.5},
]
## Les murs des maisons du décor, tour à tour : enduit, pierre, bois.
const HOUSE_WALLS: Array[int] = [KitHouse.Wall.PLASTER, KitHouse.Wall.STONE, KitHouse.Wall.WOOD, KitHouse.Wall.PLASTER]
## Le toit : pente douce ou raide, selon la maison.
const ROOF_MODELS: Array[String] = ["roof", "roof-high"]

var streets: Array[Node3D] = []
var mouths: Array[Marker3D] = []
var hills: Array[MeshInstance3D] = []
var fields: Array[MeshInstance3D] = []
## Les maisons du kit des deux rangées du fond ; celles des rues sont des modèles peints, dans `street_houses`.
var backdrop_houses: Array[Node3D] = []
var street_houses: Array[Node3D] = []
var fountain: StaticBody3D
var _tile_meshes: Dictionary = {}
var _kit_materials: Dictionary = {}
var stall: StaticBody3D
var cart: StaticBody3D
var benches: Array[Node3D] = []
var lanterns: Array[Node3D] = []
var flower_boxes: Array[Node3D] = []
var hedges: Array[Node3D] = []


func _ready() -> void:
	_build_fields()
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


# --- Les maisons du kit -------------------------------------------------------------------------

## Le matériau aquarelle d'une famille du kit, à une teinte près : un seul par couple (famille, teinte),
## partagé par toutes les maisons du décor.
func _kit_material(family: StringName, tint: Color) -> ShaderMaterial:
	var key: String = "%s/%s" % [family, tint]
	if not _kit_materials.has(key):
		var mat: ShaderMaterial = KitPainter.material(family)
		var base: Color = mat.get_shader_parameter(&"tint")
		mat.set_shader_parameter(&"tint", base * tint)
		_kit_materials[key] = mat
	return _kit_materials[key] as ShaderMaterial


## Peint un module (et tout ce qu'il porte) à l'aquarelle, dans la famille et la teinte données.
func _paint_piece(piece: Node, family: StringName, tint: Color) -> void:
	var meshes: Array[Node] = piece.find_children("*", "MeshInstance3D", true, false)
	if piece is MeshInstance3D:
		meshes.append(piece)
	for node: Node in meshes:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null:
			continue
		instance.material_override = null
		for surface: int in instance.mesh.get_surface_count():
			instance.set_surface_override_material(surface, _kit_material(family, tint))


## Une maison du kit (`KitHouse`) sans sa part de bâtiment : le décor n'est jamais un lieu à livrer, on
## ne garde donc que les modules assemblés, repeints à l'aquarelle (murs à la teinte du mur, toit à celle
## du toit). L'origine est au pied du centre du mur de façade ; la façade regarde +z.
func make_house(variant: int, width: int, depth: int, floors: int) -> Node3D:
	var kit: KitHouse = HOUSE_SCENE.instantiate() as KitHouse
	kit.width = width
	kit.depth = depth
	kit.floors = floors
	kit.wall = HOUSE_WALLS[variant % HOUSE_WALLS.size()] as KitHouse.Wall
	kit.roof_model = ROOF_MODELS[(variant >> 1) % ROOF_MODELS.size()]
	kit.door_column = variant % width
	kit.chimney = variant % 3 != 1
	kit.balcony = floors > 1 and variant % 4 == 2
	add_child(kit)
	var model: Node3D = kit.get_node("Model") as Node3D
	kit.remove_child(model)
	remove_child(kit)
	kit.free()
	var wall_tint: Color = WARM_WALLS[variant % WARM_WALLS.size()]
	var roof_tint: Color = WARM_ROOFS[variant % WARM_ROOFS.size()]
	var wall_family: StringName = KitPainter.WOOD_WALL if HOUSE_WALLS[variant % HOUSE_WALLS.size()] == KitHouse.Wall.WOOD else KitPainter.STONE_WALL
	for piece: Node in model.get_children():
		var kind: String = String(piece.get_meta(&"kit", ""))
		if kind == "":
			# Les pignons : un prisme, au ton du mur.
			_paint_piece(piece, wall_family, wall_tint)
		elif kind.begins_with("roof"):
			_paint_piece(piece, KitPainter.ROOF, roof_tint)
		elif kind == KitHouse.CHIMNEY_MODEL:
			_paint_piece(piece, KitPainter.STONE_WALL, Color.WHITE)
		else:
			_paint_piece(piece, KitPainter.family_for(kind), wall_tint)
	var house: Node3D = Node3D.new()
	house.add_child(model)
	return house


# --- Les rues -----------------------------------------------------------------------------------

## Le maillage d'un module du kit (chargé une fois) : les dalles de rue sont des `MeshInstance3D` qui le
## partagent, pas des centaines de scènes.
func _tile_mesh(model: String) -> Mesh:
	if not _tile_meshes.has(model):
		var scene: Node = (load(KIT_DIR + model + ".glb") as PackedScene).instantiate()
		var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
		if scene is MeshInstance3D:
			found.append(scene)
		_tile_meshes[model] = (found[0] as MeshInstance3D).mesh
		scene.free()
	return _tile_meshes[model] as Mesh


## Une dalle de rue du kit, posée : `kit` (le nom du module) est gardé en méta.
func _tile(model: String, family: StringName, at: Vector3) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = _tile_mesh(model)
	instance.position = at
	instance.set_surface_override_material(0, _kit_material(family, Color.WHITE))
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.set_meta(&"kit", model)
	instance.name = "%s%d" % [model.replace("-", "_"), instance.get_instance_id()]
	return instance


## `rows` rangées de rue, centrées sur l'origine de `parent` et allant le long de z : de la chaussée au
## milieu, un trottoir bordé de chaque côté.
func _lay_road(parent: Node3D, rows: int) -> void:
	for row: int in rows:
		var z: float = float(rows) * 0.5 - float(row) - 0.5
		for x: float in ROAD_COLUMNS:
			parent.add_child(_tile(ROAD_TILE, KitPainter.GROUND, Vector3(x, 0.0, z)))
		for x: float in CURB_COLUMNS:
			parent.add_child(_tile(CURB_TILE, KitPainter.STONE_WALL, Vector3(x, 0.0, z)))


## Les champs : des sillons en relief, peints, de deux teintes qui alternent.
func _build_fields() -> void:
	var holder: Node3D = _holder("Fields")
	for spec: Dictionary in FIELDS:
		var rect: Rect2 = spec["rect"]
		var rows: int = int(spec["rows"])
		var tints: Array = spec["tints"]
		var band: float = rect.size.y / float(rows)
		for row: int in rows:
			var shape: BoxMesh = BoxMesh.new()
			shape.size = Vector3(rect.size.x, FIELD_RIDGE_HEIGHT, band * FIELD_ROW_GAP)
			var at: Vector3 = Vector3(rect.position.x + rect.size.x * 0.5, FIELD_RIDGE_HEIGHT * 0.5, rect.position.y + band * (float(row) + 0.5))
			var furrow: MeshInstance3D = _mesh(shape, face(PaintedFace.FOLIAGE, tints[row % tints.size()]), at, false)
			furrow.name = "%s%d" % [spec["name"], row]
			holder.add_child(furrow)
			fields.append(furrow)


## Les rues : une rangée de dalles de chaussée et de trottoirs bordés, du bord de la place (`from`) au bord du
## village (`to`), avec une embouchure (`Mouth`) à son départ.
func _build_streets() -> void:
	var holder: Node3D = _holder("Streets")
	for spec: Dictionary in STREETS:
		var from: Vector2 = spec["from"]
		var to: Vector2 = spec["to"]
		var along: Vector2 = to - from
		var street: Node3D = Node3D.new()
		street.name = String(spec["name"])
		street.position = Vector3((from.x + to.x) * 0.5, 0.0, (from.y + to.y) * 0.5)
		street.rotation.y = atan2(along.x, along.y)
		holder.add_child(street)
		streets.append(street)
		var mouth: Marker3D = Marker3D.new()
		mouth.name = "Mouth"
		mouth.position = Vector3(0.0, 0.1, -along.length() * 0.5)
		street.add_child(mouth)
		mouths.append(mouth)
		_lay_road(street, roundi(along.length()))
	_build_roadside_houses(holder)


## Les maisons du décor, façade tournée vers la rue ou vers la place : des modèles peints (Meshy), jamais une boîte.
func _build_roadside_houses(holder: Node3D) -> void:
	var group: Node3D = _group(holder, "RoadsideHouses")
	for i: int in ROADSIDE_HOUSES.size():
		var spec: Vector4 = ROADSIDE_HOUSES[i]
		var house: Node3D = make_street_house(int(spec.w), STREET_HOUSE_SCALES[i % STREET_HOUSE_SCALES.size()])
		house.name = "RoadsideHouse%d" % i
		house.position = Vector3(spec.x, 0.0, spec.y)
		house.rotation.y = spec.z
		group.add_child(house)
		street_houses.append(house)


## Une maison de rue : le modèle peint de rang `model_index`, à l'échelle `scale_factor` de sa hauteur d'usage, son
## pied au sol, le milieu de sa façade à l'origine et sa façade vers +z ; son corps plein suit l'emprise du modèle.
func make_street_house(model_index: int, scale_factor: float) -> Node3D:
	var model: Node3D = STREET_HOUSE_MODELS[model_index].instantiate() as Node3D
	model.name = "Model"
	var bounds: AABB = HeroBuilding.mesh_bounds(model)
	var height: float = STREET_HOUSE_HEIGHTS[model_index] * scale_factor
	var model_scale: float = height / bounds.size.y
	model.transform = Transform3D(Basis.from_scale(Vector3.ONE * model_scale), Vector3(-bounds.get_center().x, -bounds.position.y, -bounds.end.z) * model_scale)
	HeroBuilding.paint_with_its_own_painting(model)
	var house: Node3D = Node3D.new()
	house.add_child(model)
	house.add_child(_house_body(Vector2(bounds.size.x, bounds.size.z) * model_scale))
	return house


## Le corps plein d'une maison du décor : une boîte sur son emprise (largeur, profondeur), derrière sa façade.
func _house_body(footprint: Vector2) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(footprint.x, ROADSIDE_BODY_HEIGHT, footprint.y)
	shape.shape = box
	shape.position = Vector3(0.0, ROADSIDE_BODY_HEIGHT * 0.5, -footprint.y * 0.5)
	body.add_child(shape)
	return body


# --- Les rangées de maisons du fond ----------------------------------------------------------------

func _build_backdrop() -> void:
	var holder: Node3D = _holder("Backdrop")
	for row: int in BACK_ROWS.size():
		var spec: Dictionary = BACK_ROWS[row]
		for i: int in int(spec["count"]):
			var house: Node3D = make_house(i + row * 3 + 1, 4 + (i + row) % 3, 3 + (i * 5 + row) % 2, 2 + (i * 3 + row) % 2)
			house.name = "%s%d" % [spec["name"], i]
			house.scale = Vector3.ONE * float(spec["scale"])
			var x: float = float(spec["x"]) + float(spec["step"]) * float(i) + 1.5 * float((i + row) % 2)
			house.position = Vector3(x, 0.0, float(spec["z"]) - 3.0 * float(i % 3))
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
	fountain.position = FOUNTAIN_POSITION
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
	var spots: Array[Vector3] = LANTERN_SPOTS.duplicate()
	spots.append_array(ROAD_LANTERN_SPOTS)
	for i: int in spots.size():
		var lantern: Node3D = KitModel.place("lantern", spots[i], 0.0, 1.3)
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
## deux brins de haie du kit, qui font le feuillage ; adossé à un mur de façade, à côté d'une porte.
func _build_flower_boxes(holder: Node3D) -> void:
	var group: Node3D = _group(holder, "FlowerBoxes")
	for i: int in FLOWER_BOXES.size():
		var spec: Vector3 = FLOWER_BOXES[i]
		var box: Node3D = Node3D.new()
		box.name = "FlowerBox%d" % i
		box.position = Vector3(spec.x, 0.0, spec.y)
		box.scale.x = spec.z / FLOWER_BOX_WIDTH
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
