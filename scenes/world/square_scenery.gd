class_name SquareScenery
extends Node3D

const VILLAGE_EDGES: StringName = &"Edges"

const FOUNTAIN_MODEL: PackedScene = preload("res://assets/models/meshy/fontaine.glb")
const FOUNTAIN_POSITION: Vector3 = Vector3(-6.5, 0.0, 3.4)
const FOUNTAIN_RADIUS: float = 1.25
const FOUNTAIN_HEIGHT: float = 2.7

const CHURCH_MODEL: PackedScene = preload("res://assets/models/meshy/eglise.glb")
const CHURCH_SPOT: Vector3 = Vector3(-14.6, 0.0, -14.2)
const CHURCH_HEIGHT: float = 12.5
const CHURCH_YAW: float = 0.72
const CHURCH_FOOTPRINT: Rect2 = Rect2(-2.6, -7.1, 5.2, 14.4)

const BRIDGE_MODEL: PackedScene = preload("res://assets/models/meshy/pont_pierre.glb")
const BRIDGE_HEIGHT: float = 2.6
const BRIDGE_DECK_SINK: float = 1.51

const WALL_MODEL: PackedScene = preload("res://assets/models/meshy/muret_rosier.glb")
const WALL_HEIGHT: float = 1.03
const GARDEN_WALLS: Array[Vector3] = [
	Vector3(-35.4, 1.35, -3.0), Vector3(18.8, 1.5, 17.4), Vector3(46.0, 1.8, 3.0),
	Vector3(-31.4, 1.5, 17.0), Vector3(-29.2, 0.1, 23.8), Vector3(-26.2, 0.02, 24.0), Vector3(-23.2, -0.06, 24.0),
]

const GARDEN_WALL_ROW: Vector3 = Vector3(-26.2, 24.0, 0.0)
const GARDEN_WALL_ROW_FOOTPRINT: Rect2 = Rect2(-4.6, -0.4, 9.2, 0.8)

const STREET_HOUSE_MODELS: Array[PackedScene] = [
	preload("res://assets/models/meshy/maison_pierre_rosier.glb"),
	preload("res://assets/models/meshy/maison_colombages.glb"),
	preload("res://assets/models/meshy/maison_tourelle.glb"),
]
const STREET_HOUSE_HEIGHTS: Array[float] = [4.4, 4.4, 3.7]
const STREET_HOUSE_FOOTPRINTS: Array[Rect2] = [Rect2(-1.75, -3.4, 3.5, 3.4), Rect2(-1.12, -2.7, 2.24, 2.7), Rect2(-1.75, -3.2, 3.5, 3.2)]
const STREET_HOUSE_SCALES: Array[float] = [1.0, 0.94, 1.04, 0.97, 1.02]
const STREET_HOUSE_BODY_HEIGHT: float = 4.0
const ROADSIDE_HOUSES: Array[Vector4] = [
	Vector4(-16.0, -4.5, 0.0, 2.0), Vector4(-20.2, -4.2, 0.1, 1.0), Vector4(-31.4, -4.4, -0.06, 0.0),
	Vector4(14.2, -4.9, 0.02, 1.0), Vector4(22.4, -4.3, 0.0, 0.0), Vector4(25.8, -4.3, -0.04, 2.0),
	Vector4(-9.2, 9.8, 2.38, 0.0), Vector4(9.6, 8.8, -2.3, 1.0),
	Vector4(-4.6, 15.6, 0.0, 2.0), Vector4(4.6, 16.4, 0.0, 1.0), Vector4(15.8, 16.0, 0.02, 0.0),
	Vector4(-3.0, -19.4, 0.12, 1.0), Vector4(0.6, -19.8, 0.0, 0.0), Vector4(4.8, -19.6, -0.05, 2.0), Vector4(8.6, -19.0, -0.12, 1.0),
]
const FARAWAY_HOUSES: Array[Vector4] = [
	Vector4(-42.0, -28.0, 0.35, 0.0), Vector4(-37.6, -29.2, 0.2, 1.0), Vector4(-33.4, -29.8, 0.08, 2.0),
	Vector4(11.6, -28.4, 0.12, 0.0), Vector4(16.2, -29.0, 0.0, 1.0), Vector4(20.8, -28.4, -0.12, 2.0),
]
const FARAWAY_SCALE: float = 1.2

const HILLS_PAINTING: Texture2D = preload("res://assets/art/decors/collines_v1.png")
const HILLS_WIDTH: float = 76.0
const HILLS: Array[Vector3] = [
	Vector3(-152.0, -2.0, -78.0), Vector3(-76.0, -2.0, -78.0), Vector3(0.0, -2.0, -78.0), Vector3(76.0, -2.0, -78.0), Vector3(152.0, -2.0, -78.0),
]

const BENCH_MODEL: PackedScene = preload("res://assets/models/meshy/mobilier/banc.glb")
const BENCH_HEIGHT: float = 1.15
const BENCH_SPOTS: Array[Vector3] = [Vector3(5.6, 0.0, -7.0), Vector3(-34.4, 0.0, -2.6), Vector3(12.8, 0.0, -16.8), Vector3(31.0, 0.0, 14.6), Vector3(-3.6, 0.0, 28.4)]
const BENCH_TURNS: Array[float] = [-0.35, 0.5, -0.5, 0.6, -0.2]
const LANTERN_MODEL: PackedScene = preload("res://assets/models/meshy/mobilier/lampadaire.glb")
const LANTERN_HEIGHT: float = 3.4
const LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-9.6, 0.0, 5.6), Vector3(-6.0, 0.0, 7.4), Vector3(-2.7, 0.0, 8.4),
	Vector3(2.4, 0.0, 7.6), Vector3(5.6, 0.0, 6.2), Vector3(9.0, 0.0, 5.0),
]
const ROAD_LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-18.2, 0.0, -2.2), Vector3(-28.4, 0.0, -2.0), Vector3(16.4, 0.0, -2.4), Vector3(26.6, 0.0, -2.3),
	Vector3(44.6, 0.0, -1.4), Vector3(-2.6, 0.0, 17.0), Vector3(2.8, 0.0, 23.0),
]
const STALL_MODEL: PackedScene = preload("res://assets/models/meshy/mobilier/etal.glb")
const STALL_SPOT: Vector3 = Vector3(8.0, 0.0, 2.6)
const STALL_TURN: float = -0.4
const STALL_HEIGHT: float = 2.7
const STALL_BODY: Vector3 = Vector3(2.2, 1.5, 0.8)
const BENCH_BODY: Vector3 = Vector3(1.7, 1.0, 0.6)
const LANTERN_POST: float = 0.18
const PARAPET: Vector3 = Vector3(6.4, 1.2, 0.5)
const PARAPET_OFFSETS: Array[float] = [-1.75, 1.75]

var hills: Array[MeshInstance3D] = []
var street_houses: Array[Node3D] = []
var faraway_houses: Array[Node3D] = []
var garden_walls: Array[Node3D] = []
var church: Node3D
var bridge: Node3D
var fountain: StaticBody3D
var stall: StaticBody3D
var benches: PaintedGroup
var lanterns: PaintedGroup


func _ready() -> void:
	street_houses = _build_houses("RoadsideHouses", ROADSIDE_HOUSES, 1.0)
	faraway_houses = _build_houses("FarawayHouses", FARAWAY_HOUSES, FARAWAY_SCALE)
	_build_landmarks()
	_build_garden_walls()
	_build_hills()
	_build_street_furniture()


static func plots() -> Array[BuildingPlot]:
	var taken: Array[BuildingPlot] = [BuildingPlot.of(Vector3(CHURCH_SPOT.x, CHURCH_SPOT.z, CHURCH_YAW), CHURCH_FOOTPRINT), BuildingPlot.of(GARDEN_WALL_ROW, GARDEN_WALL_ROW_FOOTPRINT)]
	taken.append_array(_plots_of(ROADSIDE_HOUSES, 1.0))
	taken.append_array(_plots_of(FARAWAY_HOUSES, FARAWAY_SCALE))
	return taken


static func _plots_of(houses: Array[Vector4], enlarged: float) -> Array[BuildingPlot]:
	var taken: Array[BuildingPlot] = []
	for house: Vector4 in houses:
		var footprint: Rect2 = STREET_HOUSE_FOOTPRINTS[int(house.w)]
		taken.append(BuildingPlot.of(Vector3(house.x, house.y, house.z), Rect2(footprint.position * enlarged, footprint.size * enlarged)))
	return taken


static func footprints(place: Node3D) -> Array[Rect2]:
	var taken: Array[Rect2] = []
	for solid: Node in place.find_children("*", "StaticBody3D", true, false):
		if solid.name == VILLAGE_EDGES:
			continue
		for shape: Node in solid.find_children("*", "CollisionShape3D", false, false):
			var box: BoxShape3D = (shape as CollisionShape3D).shape as BoxShape3D
			if box != null:
				var space: AABB = (shape as CollisionShape3D).global_transform * AABB(-box.size * 0.5, box.size)
				taken.append(Rect2(space.position.x, space.position.z, space.size.x, space.size.z))
	return taken


func _group(group_name: String) -> Node3D:
	var group: Node3D = Node3D.new()
	group.name = group_name
	add_child(group)
	return group


func _build_houses(group_name: String, specs: Array[Vector4], enlarged: float) -> Array[Node3D]:
	var group: Node3D = _group(group_name)
	var houses: Array[Node3D] = []
	for i: int in specs.size():
		var spec: Vector4 = specs[i]
		var house: Node3D = _make_street_house(int(spec.w), STREET_HOUSE_SCALES[i % STREET_HOUSE_SCALES.size()] * enlarged)
		house.name = "%s%d" % [group_name.trim_suffix("s"), i]
		house.position = VillageRelief.on_ground(Vector3(spec.x, 0.0, spec.y))
		house.rotation.y = spec.z
		group.add_child(house)
		houses.append(house)
	return houses


func _make_street_house(model_index: int, enlarged: float) -> Node3D:
	var house: StaticBody3D = StaticBody3D.new()
	var model: Node3D = PaintedModel.standing(STREET_HOUSE_MODELS[model_index], STREET_HOUSE_HEIGHTS[model_index] * enlarged)
	var footprint: AABB = model.transform * HeroBuilding.mesh_bounds(model)
	model.position.z -= footprint.end.z
	house.add_child(model)
	var size: Vector3 = Vector3(footprint.size.x, STREET_HOUSE_BODY_HEIGHT, footprint.size.z)
	house.add_child(_box_shape(size, Vector3(0.0, size.y * 0.5, -size.z * 0.5)))
	return house


func _box_shape(size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	return shape


func _build_landmarks() -> void:
	var group: Node3D = _group("Landmarks")
	church = Node3D.new()
	church.name = "Church"
	church.position = VillageRelief.on_ground(CHURCH_SPOT)
	church.rotation.y = CHURCH_YAW
	church.add_child(PaintedModel.standing(CHURCH_MODEL, CHURCH_HEIGHT))
	group.add_child(church)
	bridge = Node3D.new()
	bridge.name = "Bridge"
	bridge.position = Vector3(VillagePlan.RIVER_X, -BRIDGE_DECK_SINK, 0.0)
	bridge.add_child(PaintedModel.standing(BRIDGE_MODEL, BRIDGE_HEIGHT))
	group.add_child(bridge)
	for offset: float in PARAPET_OFFSETS:
		var parapet: Node3D = Node3D.new()
		parapet.position = Vector3(VillagePlan.RIVER_X, 0.0, offset)
		group.add_child(parapet)
		Solids.furniture(parapet, [Solids.box(PARAPET)])
	fountain = StaticBody3D.new()
	fountain.name = "Fountain"
	fountain.position = FOUNTAIN_POSITION
	var basin: CollisionShape3D = CollisionShape3D.new()
	var round_basin: CylinderShape3D = CylinderShape3D.new()
	round_basin.radius = FOUNTAIN_RADIUS
	round_basin.height = 0.7
	basin.shape = round_basin
	basin.position.y = 0.35
	fountain.add_child(basin)
	fountain.add_child(PaintedModel.standing(FOUNTAIN_MODEL, FOUNTAIN_HEIGHT))
	group.add_child(fountain)


func _build_garden_walls() -> void:
	var group: Node3D = _group("GardenWalls")
	for i: int in GARDEN_WALLS.size():
		var spec: Vector3 = GARDEN_WALLS[i]
		var wall: StaticBody3D = StaticBody3D.new()
		wall.name = "GardenWall%d" % i
		var model: Node3D = PaintedModel.standing(WALL_MODEL, WALL_HEIGHT)
		var size: Vector3 = (model.transform * HeroBuilding.mesh_bounds(model)).size
		wall.add_child(model)
		wall.add_child(_box_shape(size, Vector3.UP * size.y * 0.5))
		wall.position = VillageRelief.on_ground(Vector3(spec.x, 0.0, spec.z))
		wall.rotation.y = spec.y
		group.add_child(wall)
		garden_walls.append(wall)


func _build_hills() -> void:
	var group: Node3D = _group("Horizon")
	var card: QuadMesh = QuadMesh.new()
	card.size = Vector2(HILLS_WIDTH, HILLS_WIDTH * HILLS_PAINTING.get_height() / HILLS_PAINTING.get_width())
	card.center_offset = Vector3(0.0, card.size.y * 0.5, 0.0)
	var painted: StandardMaterial3D = StandardMaterial3D.new()
	painted.albedo_texture = HILLS_PAINTING
	painted.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	painted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	painted.cull_mode = BaseMaterial3D.CULL_DISABLED
	painted.disable_fog = true
	painted.roughness = 0.0
	card.material = painted
	for i: int in HILLS.size():
		var hill: MeshInstance3D = MeshInstance3D.new()
		hill.name = "Hill%d" % i
		hill.mesh = card
		hill.position = HILLS[i]
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(hill)
		hills.append(hill)


func _build_street_furniture() -> void:
	var group: Node3D = _group("StreetFurniture")
	benches = PaintedGroup.built(BENCH_MODEL, BENCH_HEIGHT, VillageRelief.all_on_ground(BENCH_SPOTS), BENCH_TURNS)
	benches.name = "Benches"
	benches.stop_the_postman(Solids.box(BENCH_BODY))
	group.add_child(benches)
	lanterns = PaintedGroup.built(LANTERN_MODEL, LANTERN_HEIGHT, VillageRelief.all_on_ground(LANTERN_SPOTS + ROAD_LANTERN_SPOTS))
	lanterns.name = "Lanterns"
	lanterns.stop_the_postman(Solids.post(LANTERN_POST))
	group.add_child(lanterns)
	stall = StaticBody3D.new()
	stall.name = "Stall"
	stall.position = VillageRelief.on_ground(STALL_SPOT)
	stall.rotation.y = STALL_TURN
	stall.add_child(PaintedModel.standing(STALL_MODEL, STALL_HEIGHT))
	stall.add_child(_box_shape(STALL_BODY, Vector3.UP * STALL_BODY.y * 0.5))
	group.add_child(stall)
