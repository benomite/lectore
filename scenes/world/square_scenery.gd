class_name SquareScenery
extends Node3D

const VILLAGE_EDGES: StringName = &"Edges"

const FOUNTAIN_MODEL: PackedScene = preload("res://assets/models/meshy/fontaine.glb")
const FOUNTAIN_POSITION: Vector3 = Vector3(-6.5, 0.0, 3.4)
const FOUNTAIN_RADIUS: float = 1.25
const FOUNTAIN_HEIGHT: float = 2.7

const CHURCH_MODEL: PackedScene = preload("res://assets/models/meshy/eglise.glb")
const CHURCH_HEIGHT: float = 12.5

const BRIDGE_MODEL: PackedScene = preload("res://assets/models/meshy/pont_pierre.glb")
const BRIDGE_HEIGHT: float = 2.6
const BRIDGE_DECK_SINK: float = 1.51

const WALL_MODEL: PackedScene = preload("res://assets/models/meshy/muret_rosier.glb")
const WALL_HEIGHT: float = 1.03
const WALL_PITCH: float = 3.0
const WALL_ROW_DEPTH: float = 0.8

const STREET_HOUSE_MODELS: Array[PackedScene] = [
	preload("res://assets/models/meshy/maison_pierre_rosier.glb"),
	preload("res://assets/models/meshy/maison_colombages.glb"),
	preload("res://assets/models/meshy/maison_tourelle.glb"),
]
const STREET_HOUSE_HEIGHTS: Array[float] = [4.4, 4.4, 3.7]
const STREET_HOUSE_FOOTPRINTS: Array[Rect2] = [Rect2(-1.75, -3.4, 3.5, 3.4), Rect2(-1.12, -2.7, 2.24, 2.7), Rect2(-1.75, -3.2, 3.5, 3.2)]
const STREET_HOUSE_SCALES: Array[float] = [1.0, 0.94, 1.04, 0.97, 1.02]
const STREET_HOUSE_BODY_HEIGHT: float = 4.0
const FARAWAY_SCALE: float = 1.2

const HILLS_PAINTING: Texture2D = preload("res://assets/art/decors/collines_v1.png")
const HILLS_WIDTH: float = 76.0
const HILLS: Array[Vector3] = [
	Vector3(-152.0, -2.0, -78.0), Vector3(-76.0, -2.0, -78.0), Vector3(0.0, -2.0, -78.0), Vector3(76.0, -2.0, -78.0), Vector3(152.0, -2.0, -78.0),
]

const BENCH_MODEL: PackedScene = preload("res://assets/models/meshy/mobilier/banc.glb")
const BENCH_HEIGHT: float = 1.15
const LANTERN_MODEL: PackedScene = preload("res://assets/models/meshy/mobilier/lampadaire.glb")
const LANTERN_HEIGHT: float = 3.4
const LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-9.6, 0.0, 5.6), Vector3(-6.0, 0.0, 7.4), Vector3(-2.7, 0.0, 8.4),
	Vector3(2.4, 0.0, 7.6), Vector3(5.6, 0.0, 6.2), Vector3(9.0, 0.0, 5.0),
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

static var roadside_plan: Array[Vector4] = VillagePlan.rows(VillagePlan.map["roadside_houses"])
static var faraway_plan: Array[Vector4] = VillagePlan.rows(VillagePlan.map["faraway_houses"])
static var garden_wall_plan: Array[Vector4] = VillagePlan.rows(VillagePlan.map["garden_walls"])
static var bench_plan: Array[Vector3] = VillagePlan.spots(VillagePlan.map["benches"])
static var road_lantern_plan: PackedVector2Array = VillagePlan.points(VillagePlan.map["lanterns"])

var hills: Array[MeshInstance3D] = []
var street_houses: Array[Node3D] = []
var faraway_houses: Array[Node3D] = []
var garden_walls: Array[Node3D] = []
var church: Node3D
var bridges: Array[Node3D] = []
var ford: SteppingStones
var fountain: StaticBody3D
var stall: StaticBody3D
var benches: PaintedGroup
var lanterns: PaintedGroup


func _ready() -> void:
	street_houses = _build_houses("RoadsideHouses", roadside_plan, 1.0)
	faraway_houses = _build_houses("FarawayHouses", faraway_plan, FARAWAY_SCALE)
	_build_landmarks()
	_build_garden_walls()
	_build_hills()
	_build_street_furniture()


static func plots() -> Array[BuildingPlot]:
	var taken: Array[BuildingPlot] = [BuildingPlot.of(VillagePlan.church, VillagePlan.church_footprint)]
	for row: Vector4 in garden_wall_plan:
		var size: Vector2 = Vector2(row.w * WALL_PITCH, WALL_ROW_DEPTH)
		taken.append(BuildingPlot.of(Vector3(row.x, row.y, row.z), Rect2(-size * 0.5, size)))
	for bench: Vector3 in bench_plan:
		taken.append(BuildingPlot.of(bench, Rect2(-Vector2(BENCH_BODY.x, BENCH_BODY.z) * 0.5, Vector2(BENCH_BODY.x, BENCH_BODY.z))))
	taken.append_array(_plots_of(roadside_plan, 1.0))
	taken.append_array(_plots_of(faraway_plan, FARAWAY_SCALE))
	return taken


static func bench_places() -> PackedVector2Array:
	return PackedVector2Array(bench_plan.map(func(bench: Vector3) -> Vector2: return Vector2(bench.x, bench.y)))


static func bench_turns() -> Array[float]:
	var turns: Array[float] = []
	for bench: Vector3 in bench_plan:
		turns.append(bench.z)
	return turns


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
	church.position = VillageRelief.on_ground(Vector3(VillagePlan.church.x, 0.0, VillagePlan.church.y))
	church.rotation.y = VillagePlan.church.z
	church.add_child(PaintedModel.standing(CHURCH_MODEL, CHURCH_HEIGHT))
	group.add_child(church)
	for crossing: RiverCrossing in VillagePlan.crossings_of_kind(RiverCrossing.BRIDGE):
		bridges.append(_build_bridge(crossing, group))
	ford = SteppingStones.across(VillagePlan.crossing("Ford"))
	group.add_child(ford)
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


func _build_bridge(crossing: RiverCrossing, group: Node3D) -> Node3D:
	var bridge: Node3D = Node3D.new()
	bridge.name = "Bridge%d" % bridges.size()
	bridge.transform = crossing.stand(0.0)
	var model: Node3D = PaintedModel.standing(BRIDGE_MODEL, BRIDGE_HEIGHT)
	model.position.y -= BRIDGE_DECK_SINK
	bridge.add_child(model)
	group.add_child(bridge)
	for offset: float in PARAPET_OFFSETS:
		var parapet: Node3D = Node3D.new()
		parapet.position.z = offset
		bridge.add_child(parapet)
		Solids.furniture(parapet, [Solids.box(PARAPET)])
	return bridge


func _build_garden_walls() -> void:
	var group: Node3D = _group("GardenWalls")
	for row: Vector4 in garden_wall_plan:
		var middle: Transform3D = Transform3D(Basis(Vector3.UP, row.z), Vector3(row.x, 0.0, row.y))
		for i: int in int(row.w):
			var stand: Transform3D = middle.translated_local(Vector3.RIGHT * (i - (row.w - 1.0) * 0.5) * WALL_PITCH)
			garden_walls.append(_build_garden_wall(stand, group))


func _build_garden_wall(stand: Transform3D, group: Node3D) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.name = "GardenWall%d" % garden_walls.size()
	var model: Node3D = PaintedModel.standing(WALL_MODEL, WALL_HEIGHT)
	var size: Vector3 = (model.transform * HeroBuilding.mesh_bounds(model)).size
	wall.add_child(model)
	wall.add_child(_box_shape(size, Vector3.UP * size.y * 0.5))
	wall.transform = Transform3D(stand.basis, VillageRelief.on_ground(stand.origin))
	group.add_child(wall)
	return wall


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
	benches = PaintedGroup.built(BENCH_MODEL, BENCH_HEIGHT, VillageRelief.standing(bench_places()), bench_turns())
	benches.name = "Benches"
	benches.stop_the_postman(Solids.box(BENCH_BODY))
	group.add_child(benches)
	lanterns = PaintedGroup.built(LANTERN_MODEL, LANTERN_HEIGHT, VillageRelief.all_on_ground(LANTERN_SPOTS) + VillageRelief.standing(road_lantern_plan))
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
