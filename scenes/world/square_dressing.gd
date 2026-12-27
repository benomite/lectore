class_name SquareDressing
extends Node3D
## Habille la place du bureau de poste (#175) : réunit le matériau « face peinte » (#170), la vie de la
## place (#173 villageois et oiseaux, #174 vent et lumière) sur le monde du village. À poser à la racine
## du monde (`PostOfficeSquare`) ; il attend un `Ground`, un `Sun`, un `Postman` et les bâtiments.
##
## Rien ici ne bloque le facteur : les arbres, le villageois et les oiseaux n'ont ni corps ni zone.

## Où poussent les arbres (derrière les maisons, et au fond du bout ouest de la place, jamais au premier
## plan d'une caméra ni sur le chemin du facteur).
const TREE_SPOTS: Array[Vector3] = [Vector3(-17.4, 0.0, 2.2), Vector3(-12.6, 0.0, -4.8), Vector3(-6.0, 0.0, -4.8), Vector3(6.0, 0.0, -4.8), Vector3(13.0, 0.0, -4.8)]
## Le chemin du villageois : le long de la place, devant les maisons, côté caméra, en contournant l'étal et la
## fontaine (#169, #249).
const VILLAGER_PATH: Array[Vector3] = [Vector3(-15.6, 0.0, 4.8), Vector3(-8.0, 0.0, 5.6), Vector3(-3.2, 0.0, 6.6), Vector3(3.2, 0.0, 6.6), Vector3(8.0, 0.0, 4.8), Vector3(15.6, 0.0, 4.6)]
## Les perchoirs des oiseaux, au sol, près de chaque lieu.
const PERCHES: Array[Vector3] = [Vector3(-11.0, 0.0, 4.0), Vector3(-9.5, 0.0, 5.0), Vector3(-2.0, 0.0, 5.5), Vector3(2.5, 0.0, 5.0), Vector3(9.0, 0.0, 4.5), Vector3(11.5, 0.0, 5.5)]

## Tous les arbres sont le feuillu rond du kit Kenney (#252) : les autres arbres du kit sont des sapins
## pointus, qui ne sont pas dans la palette de la place. Il fait un mètre de large et presque trois de haut :
## agrandi pour faire un arbre de place, plus ou moins d'un endroit à l'autre, que le vent balance.
const TREE_MODEL: String = "tree-high-round"
const TREE_SCALE: float = 1.8
const TREE_SCALE_VARIATION: Array[float] = [1.0, 0.88, 1.1, 0.94, 1.06]

## Les ombres de nuages sur la place (#211) : un voile qui passe, plus léger que l'ombre d'une maison ; à
## pleine force (0,4) elles posaient de grandes taches grises sur le sol.
const CLOUD_STRENGTH: float = 0.1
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
	# Les modèles du kit posés dans la scène (la bannière rouge de la poste) reçoivent l'aquarelle comme les autres.
	KitModel.paint_scene_models(self)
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


## Un arbre du kit (#224), tourné d'un cap différent à chaque endroit, que le vent balance : le tronc reste
## ancré par le pied, la couronne se balance (`FoliageSway` garde la texture du kit).
func _make_tree(index: int) -> Node3D:
	var tree: Node3D = Node3D.new()
	tree.name = "Tree%d" % index
	var model: Node3D = KitModel.place(TREE_MODEL, Vector3.ZERO, 1.3 * float(index), TREE_SCALE * TREE_SCALE_VARIATION[index % TREE_SCALE_VARIATION.size()])
	model.name = "Model"
	tree.add_child(model)
	var sway: FoliageSway = FoliageSway.new()
	sway.name = "Sway"
	sway.targets = KitModel.meshes(model)
	sway.strength = 0.18
	tree.add_child(sway)
	sways.append(sway)
	return tree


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
