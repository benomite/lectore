class_name SquareDressing
extends Node3D

const VILLAGER_PATH: Array[Vector3] = [Vector3(-3.4, 0.0, 2.0), Vector3(-1.0, 0.0, 4.8), Vector3(4.4, 0.0, 4.2), Vector3(5.6, 0.0, 0.6), Vector3(2.8, 0.0, -3.4), Vector3(-2.8, 0.0, -2.8)]
const PERCHES: Array[Vector3] = [Vector3(-3.2, 0.0, -6.0), Vector3(3.4, 0.0, -6.0), Vector3(-5.5, 0.0, 2.0), Vector3(5.0, 0.0, -1.5), Vector3(-15.0, 0.0, -1.5), Vector3(14.0, 0.0, -1.5)]
const BIRD_ESCAPE_DISTANCE: float = 40.0

@export var with_life: bool = true

var villager: Villager
var flock: BirdFlock
var light: MovingLight
var garden: VillageGarden
var ground: VillageGround
var water: VillageWater


func _enter_tree() -> void:
	_stand_the_houses()
	_seat_the_path_decor()
	_fence_the_village()


func _ready() -> void:
	_paint_ground()
	_fill_the_water()
	KitModel.paint_scene_models(self)
	_plant_garden()
	if with_life:
		_add_villager()
		_add_birds()
		_add_light()
		_add_life()


func _stand_the_houses() -> void:
	for house_name: String in VillagePlan.houses:
		var stand: Vector3 = VillagePlan.houses[house_name]
		var house: Node3D = find_child(house_name) as Node3D
		house.position = VillageRelief.on_ground(Vector3(stand.x, 0.0, stand.y))
		house.rotation.y = stand.z


func _seat_the_path_decor() -> void:
	for piece: Node3D in find_children("Lane*", "Node3D") + find_children("VegetableBed*") + find_children("Pond", "Node3D") + find_children("Postman"):
		piece.position = VillageRelief.on_ground(Vector3(piece.position.x, 0.0, piece.position.z))


func _fence_the_village() -> void:
	var inside: Rect2 = VillagePlan.edges
	var middle: Vector2 = inside.get_center()
	for fence: Array in [["North", middle.x, inside.position.y], ["South", middle.x, inside.end.y], ["West", inside.position.x, middle.y], ["East", inside.end.x, middle.y]]:
		(get_node("Edges/%s" % fence[0]) as Node3D).position = Vector3(fence[1], 1.0, fence[2])


func _paint_ground() -> void:
	var doors: Array[Vector3] = []
	for building: Building in _buildings():
		doors.append(building.door().global_position)
	ground = VillageGround.new(doors)
	var land: MeshInstance3D = get_node(^"Ground") as MeshInstance3D
	land.mesh = VillageRelief.sculpted().mesh
	land.material_override = ground.material()


func _fill_the_water() -> void:
	water = VillageWater.new()
	water.name = "Water"
	add_child(water)
	var ink: ShaderMaterial = (get_node(^"Camera/InkLines") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
	water.keep_the_ink_above(ink)


func _buildings() -> Array[Building]:
	var buildings: Array[Building] = []
	for node: Node in find_children("*", "Building", true, false):
		buildings.append(node as Building)
	return buildings


func _plant_garden() -> void:
	var taken: Array[Rect2] = SquareScenery.footprints(self)
	garden = VillageGarden.new()
	garden.name = "Garden"
	add_child(garden)
	garden.grow(ground, taken)
	var postman: Postman = get_node(^"Postman") as Postman
	postman.walk_height = VillageRelief.walk_height_at
	postman.water_depth = VillageRelief.water_depth_at
	postman.rippled.connect(water.ripple_from)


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
	flock.arrive_flying = false
	flock.escape_distance = BIRD_ESCAPE_DISTANCE
	var perches: Node3D = Node3D.new()
	perches.name = "Perches"
	flock.add_child(perches)
	for spot: Vector3 in PERCHES:
		var marker: Node3D = Node3D.new()
		marker.position = VillageRelief.on_ground(spot)
		perches.add_child(marker)
	add_child(flock)


func _add_life() -> void:
	var life: VillageLife = VillageLife.new()
	life.name = "Life"
	add_child(life)


func _add_light() -> void:
	light = MovingLight.new()
	light.name = "Light"
	light.sun = get_node(^"Sun") as DirectionalLight3D
	light.clouds = false
	add_child(light)
