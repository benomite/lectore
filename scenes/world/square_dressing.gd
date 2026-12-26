class_name SquareDressing
extends Node3D
## Habille la place du bureau de poste (#175) : réunit le matériau « face peinte » (#170), la vie de la
## place (#173 villageois et oiseaux, #174 vent et lumière) sur le monde du village. À poser à la racine
## du monde (`PostOfficeSquare`) ; il attend un `Ground`, un `Sun`, un `Postman` et les bâtiments.
##
## Rien ici ne bloque le facteur : les arbres, le villageois et les oiseaux n'ont ni corps ni zone.

## Où poussent les arbres (sur la ligne des maisons, entre les bâtiments, jamais sur le chemin du facteur).
const TREE_SPOTS: Array[Vector3] = [Vector3(-17.8, 0.0, 5.5), Vector3(17.8, 0.0, 5.5), Vector3(-12.6, 0.0, -4.8), Vector3(-6.0, 0.0, -4.8), Vector3(6.0, 0.0, -4.8), Vector3(13.0, 0.0, -4.8)]
## Le chemin du villageois : le long de la place, devant les maisons, côté caméra, en contournant la fontaine (#169).
const VILLAGER_PATH: Array[Vector3] = [Vector3(-16.0, 0.0, 4.6), Vector3(-8.0, 0.0, 5.6), Vector3(-3.2, 0.0, 6.6), Vector3(3.2, 0.0, 6.6), Vector3(8.0, 0.0, 5.6), Vector3(16.0, 0.0, 4.6)]
## Les perchoirs des oiseaux, au sol, près de chaque lieu.
const PERCHES: Array[Vector3] = [Vector3(-11.0, 0.0, 4.0), Vector3(-9.5, 0.0, 5.0), Vector3(-2.0, 0.0, 5.5), Vector3(2.5, 0.0, 5.0), Vector3(9.0, 0.0, 4.5), Vector3(11.5, 0.0, 5.5)]

## Le tronc (#199) : assez épais pour se lire comme un tronc, et assez haut pour entrer dans la couronne.
const TRUNK_TOP_RADIUS: float = 0.2
const TRUNK_BOTTOM_RADIUS: float = 0.3
const TRUNK_HEIGHT: float = 2.5
## L'écorce : un brun chaud (sépia + ocre), plus sombre que les murs.
const BARK: Color = Color(0.51, 0.4, 0.28)
## Les masses de la couronne : centre (x, y, z) et rayon (w).
const FOLIAGE_BLOBS: Array[Vector4] = [
	Vector4(0.0, 2.95, 0.0, 1.0),
	Vector4(-0.85, 2.4, 0.25, 0.85),
	Vector4(0.85, 2.5, -0.2, 0.9),
	Vector4(0.1, 2.45, 0.75, 0.8),
	Vector4(-0.2, 2.6, -0.7, 0.8),
]
## Les tons du feuillage : le vert tilleul de la palette et deux voisins, d'une masse à l'autre. Ils
## multiplient la peinture verte de Gemini : clairs, pour un feuillage tendre et pas un vert sombre.
const FOLIAGE_TINTS: Array[Color] = [Color(0.9, 1.0, 0.75), Color(0.82, 0.94, 0.7), Color(0.96, 1.0, 0.78)]

## Les ombres de nuages sur la place (#211) : un voile qui passe, plus léger que l'ombre d'une maison ; à
## pleine force (0,4) elles posaient de grandes taches grises sur le sol.
const CLOUD_STRENGTH: float = 0.18
## Où fuit un oiseau qui n'a plus de perchoir libre (#211) : assez loin pour sortir de l'image, au lieu
## de rester suspendu dans le ciel.
const BIRD_ESCAPE_DISTANCE: float = 40.0

@export var with_life: bool = true

var trees: Array[Node3D] = []
var villager: Villager
var flock: BirdFlock
var light: MovingLight
var sways: Array[FoliageSway] = []


func _ready() -> void:
	_paint_ground()
	_paint_buildings()
	_plant_trees()
	if with_life:
		_add_villager()
		_add_birds()
		_add_light()


func _paint_ground() -> void:
	var ground: MeshInstance3D = get_node_or_null(^"Ground") as MeshInstance3D
	if ground != null:
		# Lavé (#199) : un sol clair et calme, plus clair que les maisons ; le facteur et le villageois s'en détachent.
		ground.set_surface_override_material(0, PaintedFace.washed_ground())


func _paint_buildings() -> void:
	var buildings: Array[Building] = []
	_collect_buildings(self, buildings)
	for building: Building in buildings:
		building.painted_volume = true


func _collect_buildings(node: Node, into: Array[Building]) -> void:
	for child: Node in node.get_children():
		if child is Building:
			into.append(child as Building)
		else:
			_collect_buildings(child, into)


func _plant_trees() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Trees"
	add_child(holder)
	for i: int in TREE_SPOTS.size():
		var tree: Node3D = _make_tree(i)
		tree.position = TREE_SPOTS[i]
		holder.add_child(tree)
		trees.append(tree)


## Un tronc (bois peint, évasé au pied, deux branches) et cinq masses de feuillage peint, en tons de
## tilleul, qui se balancent dans le vent. Le feuillage est éclairé en douceur (`PaintedFace.FOLIAGE`).
func _make_tree(index: int) -> Node3D:
	var tree: Node3D = Node3D.new()
	tree.name = "Tree%d" % index
	var trunk: MeshInstance3D = _bark_part("Trunk", TRUNK_TOP_RADIUS, TRUNK_BOTTOM_RADIUS, TRUNK_HEIGHT)
	trunk.position = Vector3(0.0, TRUNK_HEIGHT * 0.5, 0.0)
	tree.add_child(trunk)
	var root: MeshInstance3D = _bark_part("Root", TRUNK_BOTTOM_RADIUS, TRUNK_BOTTOM_RADIUS * 1.45, 0.3)
	root.position = Vector3(0.0, 0.15, 0.0)
	tree.add_child(root)
	# Deux branches qui partent du tronc vers les masses de côté (on les devine entre les feuilles).
	for side: int in 2:
		var tilt: float = 0.7 if side == 0 else -0.7
		var branch: MeshInstance3D = _bark_part("Branch%d" % side, 0.06, 0.11, 1.0)
		branch.basis = Basis(Vector3.BACK, tilt)
		branch.position = Vector3(0.0, 1.8, 0.0) + branch.basis * Vector3(0.0, 0.5, 0.0)
		tree.add_child(branch)
	var blobs: Array[MeshInstance3D] = []
	for i: int in FOLIAGE_BLOBS.size():
		var spec: Vector4 = FOLIAGE_BLOBS[i]
		var blob: MeshInstance3D = MeshInstance3D.new()
		blob.name = "Foliage%d" % i
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = spec.w
		ball.height = spec.w * 2.0
		blob.mesh = ball
		blob.position = Vector3(spec.x, spec.y, spec.z)
		blob.scale = Vector3(1.0, 0.88, 1.0)
		var leaves: ShaderMaterial = PaintedFace.material(PaintedFace.FOLIAGE)
		leaves.set_shader_parameter(&"tint", FOLIAGE_TINTS[(i + index) % FOLIAGE_TINTS.size()])
		blob.set_surface_override_material(0, leaves)
		tree.add_child(blob)
		blobs.append(blob)
	var sway: FoliageSway = FoliageSway.new()
	sway.name = "Sway"
	sway.targets = blobs
	sway.strength = 0.18
	tree.add_child(sway)
	sways.append(sway)
	return tree


## Un morceau de bois de l'arbre (tronc, pied, branche) : un cylindre en face peinte couleur d'écorce.
func _bark_part(part_name: String, top_radius: float, bottom_radius: float, height: float) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = top_radius
	cylinder.bottom_radius = bottom_radius
	cylinder.height = height
	part.mesh = cylinder
	var bark: ShaderMaterial = PaintedFace.material(PaintedFace.WALL)
	bark.set_shader_parameter(&"tint", BARK)
	part.set_surface_override_material(0, bark)
	return part


func _add_villager() -> void:
	var path: Path3D = Path3D.new()
	path.name = "VillagerPath"
	var curve: Curve3D = Curve3D.new()
	for point: Vector3 in VILLAGER_PATH:
		curve.add_point(point)
	path.curve = curve
	add_child(path)
	villager = Villager.new()
	villager.name = "Villager"
	villager.path_node = NodePath("../VillagerPath")
	villager.speed = 0.9
	villager.end_mode = Villager.EndMode.PING_PONG
	villager.pause_offsets = PackedFloat32Array([9.0, 20.0, 31.0])
	add_child(villager)


func _add_birds() -> void:
	flock = BirdFlock.new()
	flock.name = "Flock"
	flock.postman_path = NodePath("../Postman")
	flock.count = 4
	# La volée est déjà posée quand la tournée commence (#211) : elle ne traverse pas le ciel au départ.
	flock.arrive_flying = false
	flock.escape_distance = BIRD_ESCAPE_DISTANCE
	var perches: Node3D = Node3D.new()
	perches.name = "Perches"
	flock.add_child(perches)
	for spot: Vector3 in PERCHES:
		var marker: Node3D = Node3D.new()
		marker.position = spot
		perches.add_child(marker)
	add_child(flock)


func _add_light() -> void:
	light = MovingLight.new()
	light.name = "Light"
	light.sun = get_node_or_null(^"Sun") as DirectionalLight3D
	light.cloud_area = Vector2(46.0, 22.0)
	light.cloud_strength = CLOUD_STRENGTH
	light.position = Vector3(0.0, 0.0, 1.0)
	add_child(light)
