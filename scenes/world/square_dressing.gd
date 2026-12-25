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
		ground.set_surface_override_material(0, PaintedFace.material(PaintedFace.GROUND))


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


## Un tronc (bois peint) et trois masses de feuillage peint qui se balancent dans le vent.
func _make_tree(index: int) -> Node3D:
	var tree: Node3D = Node3D.new()
	tree.name = "Tree%d" % index
	var trunk: MeshInstance3D = MeshInstance3D.new()
	trunk.name = "Trunk"
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.16
	cylinder.bottom_radius = 0.24
	cylinder.height = 2.0
	trunk.mesh = cylinder
	trunk.position = Vector3(0.0, 1.0, 0.0)
	trunk.set_surface_override_material(0, PaintedFace.material(PaintedFace.WALL))
	tree.add_child(trunk)
	var blobs: Array[MeshInstance3D] = []
	for offset: Vector3 in [Vector3(0.0, 2.7, 0.0), Vector3(-0.8, 2.2, 0.2), Vector3(0.8, 2.3, -0.2)]:
		var blob: MeshInstance3D = MeshInstance3D.new()
		blob.name = "Foliage%d" % blobs.size()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.95
		ball.height = 1.9
		blob.mesh = ball
		blob.position = offset
		blob.set_surface_override_material(0, PaintedFace.material(PaintedFace.FOLIAGE))
		tree.add_child(blob)
		blobs.append(blob)
	var sway: FoliageSway = FoliageSway.new()
	sway.name = "Sway"
	sway.targets = blobs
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
	light.position = Vector3(0.0, 0.0, 1.0)
	add_child(light)
