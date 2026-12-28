class_name SquareDressing
extends Node3D

const VILLAGER_PATH: Array[Vector3] = [Vector3(-6.5, 0.0, 3.6), Vector3(-3.0, 0.0, 4.2), Vector3(3.0, 0.0, 4.2), Vector3(5.0, 0.0, 3.4)]
const PERCHES: Array[Vector3] = [Vector3(-3.2, 0.0, -6.0), Vector3(3.4, 0.0, -6.0), Vector3(-5.5, 0.0, 2.0), Vector3(5.0, 0.0, -1.5), Vector3(-15.0, 0.0, -1.5), Vector3(14.0, 0.0, -1.5)]
const BIRD_ESCAPE_DISTANCE: float = 40.0

@export var with_life: bool = true

var villager: Villager
var flock: BirdFlock
var light: MovingLight
var garden: VillageGarden
var ground: VillageGround


func _ready() -> void:
	_paint_ground()
	KitModel.paint_scene_models(self)
	_plant_garden()
	if with_life:
		_add_villager()
		_add_birds()
		_add_light()
		_add_life()


func _paint_ground() -> void:
	var doors: Array[Vector3] = []
	for building: Building in _buildings():
		doors.append(building.door().global_position)
	ground = VillageGround.new(SquareScenery.STREETS, SquareScenery.STREET_WIDTH, doors)
	(get_node(^"Ground") as MeshInstance3D).set_surface_override_material(0, ground.material())


func _buildings() -> Array[Building]:
	var buildings: Array[Building] = []
	for node: Node in find_children("*", "Building", true, false):
		buildings.append(node as Building)
	return buildings


func _plant_garden() -> void:
	var taken: Array[Rect2] = (get_node(^"Scenery") as SquareScenery).footprints()
	for building: Building in _buildings():
		var half_width: float = building.facade_half_width()
		var facade: Vector3 = building.global_position
		taken.append(Rect2(facade.x - half_width, facade.z - half_width * 2.0, half_width * 2.0, half_width * 2.0 + 0.6))
	garden = VillageGarden.new()
	garden.name = "Garden"
	add_child(garden)
	garden.grow(ground, taken)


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
		marker.position = spot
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
