class_name SquareScenery
extends Node3D

const STREETS: Array[Dictionary] = [
	{"name": "StreetWest", "from": Vector2(-10.0, 0.0), "to": Vector2(-36.0, 0.0)},
	{"name": "StreetEast", "from": Vector2(10.0, 0.0), "to": Vector2(43.0, 0.0)},
	{"name": "StreetSouth", "from": Vector2(0.0, 7.0), "to": Vector2(0.0, 27.0)},
	{"name": "StreetGardens", "from": Vector2(-22.0, 18.0), "to": Vector2(22.0, 18.0)},
	{"name": "PathLibrary", "from": Vector2(-22.5, -1.5), "to": Vector2(-22.5, -17.0)},
	{"name": "PathRiver", "from": Vector2(34.0, -1.5), "to": Vector2(34.0, -16.0)},
	{"name": "PathShore", "from": Vector2(42.0, -1.5), "to": Vector2(42.0, -16.0)},
]
const STREET_WIDTH: float = 3.0

const FOUNTAIN_MODEL: PackedScene = preload("res://assets/models/meshy/fontaine.glb")
const FOUNTAIN_POSITION: Vector3 = Vector3.ZERO
const FOUNTAIN_RADIUS: float = 1.25
const FOUNTAIN_HEIGHT: float = 2.7

const CHURCH_MODEL: PackedScene = preload("res://assets/models/meshy/eglise.glb")
const CHURCH_SPOT: Vector3 = Vector3(-9.0, 0.0, -25.0)
const CHURCH_HEIGHT: float = 12.5
const CHURCH_YAW: float = 0.45

const BRIDGE_MODEL: PackedScene = preload("res://assets/models/meshy/pont_pierre.glb")
const BRIDGE_HEIGHT: float = 2.6
const BRIDGE_DECK_SINK: float = 1.9

const WALL_MODEL: PackedScene = preload("res://assets/models/meshy/muret_rosier.glb")
const WALL_HEIGHT: float = 1.5
const GARDEN_WALLS: Array[Vector3] = [
	Vector3(-37.4, PI * 0.5, 0.0), Vector3(-19.8, 0.0, -9.5), Vector3(19.0, 0.0, -9.5),
	Vector3(-4.6, 0.0, 13.0), Vector3(4.6, 0.0, 13.0), Vector3(45.6, PI * 0.5, 0.0),
	Vector3(-14.0, 0.0, 8.6), Vector3(14.0, 0.0, 8.6), Vector3(26.0, 0.0, 14.0), Vector3(-26.0, 0.0, 15.0),
]

const STREET_HOUSE_MODELS: Array[PackedScene] = [
	preload("res://assets/models/meshy/maison_pierre_rosier.glb"),
	preload("res://assets/models/meshy/maison_colombages.glb"),
	preload("res://assets/models/meshy/maison_tourelle.glb"),
]
const STREET_HOUSE_HEIGHTS: Array[float] = [4.4, 4.4, 3.7]
const STREET_HOUSE_SCALES: Array[float] = [1.0, 0.94, 1.04, 0.97, 1.02]
const STREET_HOUSE_BODY_HEIGHT: float = 4.0
const ROADSIDE_HOUSES: Array[Vector4] = [
	Vector4(-8.6, -7.8, 0.12, 0.0), Vector4(8.6, -7.8, -0.12, 2.0),
	Vector4(-34.4, -4.4, 0.1, 1.0), Vector4(22.6, -4.6, 0.0, 0.0),
	Vector4(-21.0, 15.0, 0.0, 2.0), Vector4(-6.6, 15.2, 0.0, 1.0), Vector4(6.6, 15.2, 0.0, 1.0), Vector4(21.0, 15.0, 0.0, 0.0),
]
const FARAWAY_HOUSES: Array[Vector4] = [
	Vector4(-36.0, -28.0, 0.2, 0.0), Vector4(-28.5, -25.0, -0.1, 1.0), Vector4(-19.0, -26.0, 0.3, 2.0),
	Vector4(-1.5, -23.0, -0.2, 0.0), Vector4(4.5, -26.0, 0.1, 1.0), Vector4(11.0, -23.5, -0.25, 2.0),
	Vector4(16.5, -28.0, 0.15, 0.0), Vector4(27.0, -27.0, -0.1, 1.0), Vector4(49.0, -24.0, -0.3, 2.0),
]
const FARAWAY_SCALE: float = 1.2

const HILLS_PAINTING: Texture2D = preload("res://assets/art/decors/collines_v1.png")
const HILLS_WIDTH: float = 120.0
const HILLS: Array[Vector3] = [Vector3(-118.0, -3.0, -78.0), Vector3(0.0, -3.0, -78.0), Vector3(118.0, -3.0, -78.0)]

const BENCHES: Array[Vector4] = [
	Vector4(6.4, -4.8, PI * 0.5, 2.0),
	Vector4(-6.4, -4.8, PI * 0.5, 2.0),
	Vector4(31.4, -13.0, 0.0, 2.0),
	Vector4(-22.5, -16.0, PI * 0.5, 2.0),
]
const LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-8.5, 0.0, 6.6), Vector3(-5.1, 0.0, 6.6), Vector3(-1.9, 0.0, 6.6),
	Vector3(1.9, 0.0, 6.6), Vector3(5.1, 0.0, 6.6), Vector3(8.5, 0.0, 6.6),
]
const ROAD_LANTERN_SPOTS: Array[Vector3] = [
	Vector3(-14.0, 0.0, -1.9), Vector3(-25.0, 0.0, -1.9), Vector3(18.8, 0.0, -1.9), Vector3(32.2, 0.0, -1.9),
	Vector3(43.8, 0.0, -1.9), Vector3(-2.1, 0.0, 16.0), Vector3(2.1, 0.0, 20.4),
]
const STALL_SPOT: Vector3 = Vector3(7.0, 0.0, 5.4)
const STALL_SCALE: float = 1.5
const CART_SPOT: Vector3 = Vector3(-7.0, 0.0, 5.4)
const CART_SCALE: float = 1.2
const STOOL_SPOTS: Array[Vector3] = [Vector3(5.2, 0.0, 5.0), Vector3(8.9, 0.0, 4.6)]

var streets: Array[Node3D] = []
var mouths: Array[Marker3D] = []
var hills: Array[MeshInstance3D] = []
var street_houses: Array[Node3D] = []
var faraway_houses: Array[Node3D] = []
var garden_walls: Array[Node3D] = []
var church: Node3D
var bridge: Node3D
var fountain: StaticBody3D
var stall: StaticBody3D
var cart: StaticBody3D
var benches: Array[Node3D] = []
var lanterns: Array[Node3D] = []


func _ready() -> void:
	_mark_streets()
	street_houses = _build_houses("RoadsideHouses", ROADSIDE_HOUSES, 1.0)
	faraway_houses = _build_houses("FarawayHouses", FARAWAY_HOUSES, FARAWAY_SCALE)
	_build_landmarks()
	_build_garden_walls()
	_build_hills()
	_build_benches()
	_build_lanterns()
	_build_market()


func footprints() -> Array[Rect2]:
	var taken: Array[Rect2] = []
	for shape: Node in find_children("*", "CollisionShape3D", true, false):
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


func _mark_streets() -> void:
	var group: Node3D = _group("Streets")
	for spec: Dictionary in STREETS:
		var from: Vector2 = spec["from"]
		var to: Vector2 = spec["to"]
		var along: Vector2 = to - from
		var street: Node3D = Node3D.new()
		street.name = String(spec["name"])
		street.position = Vector3((from.x + to.x) * 0.5, 0.0, (from.y + to.y) * 0.5)
		street.rotation.y = atan2(along.x, along.y)
		group.add_child(street)
		streets.append(street)
		var mouth: Marker3D = Marker3D.new()
		mouth.name = "Mouth"
		mouth.position = Vector3(0.0, 0.1, -along.length() * 0.5)
		street.add_child(mouth)
		mouths.append(mouth)


func _build_houses(group_name: String, specs: Array[Vector4], enlarged: float) -> Array[Node3D]:
	var group: Node3D = _group(group_name)
	var houses: Array[Node3D] = []
	for i: int in specs.size():
		var spec: Vector4 = specs[i]
		var house: Node3D = _make_street_house(int(spec.w), STREET_HOUSE_SCALES[i % STREET_HOUSE_SCALES.size()] * enlarged)
		house.name = "%s%d" % [group_name.trim_suffix("s"), i]
		house.position = Vector3(spec.x, 0.0, spec.y)
		house.rotation.y = spec.z
		group.add_child(house)
		houses.append(house)
	return houses


func _make_street_house(model_index: int, enlarged: float) -> Node3D:
	var house: StaticBody3D = StaticBody3D.new()
	var model: Node3D = _painted_model(STREET_HOUSE_MODELS[model_index], STREET_HOUSE_HEIGHTS[model_index] * enlarged)
	var footprint: AABB = model.transform * HeroBuilding.mesh_bounds(model)
	model.position.z -= footprint.end.z
	house.add_child(model)
	var size: Vector3 = Vector3(footprint.size.x, STREET_HOUSE_BODY_HEIGHT, footprint.size.z)
	house.add_child(_box_shape(size, Vector3(0.0, size.y * 0.5, -size.z * 0.5)))
	return house


func _painted_model(scene: PackedScene, height: float) -> Node3D:
	var model: Node3D = scene.instantiate() as Node3D
	model.name = "Model"
	var bounds: AABB = HeroBuilding.mesh_bounds(model)
	var enlarged: float = height / bounds.size.y
	var foot: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	model.transform = Transform3D(Basis.from_scale(Vector3.ONE * enlarged), -foot * enlarged)
	HeroBuilding.paint_with_its_own_painting(model)
	return model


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
	church.position = CHURCH_SPOT
	church.rotation.y = CHURCH_YAW
	church.add_child(_painted_model(CHURCH_MODEL, CHURCH_HEIGHT))
	group.add_child(church)
	bridge = Node3D.new()
	bridge.name = "Bridge"
	bridge.position = Vector3(VillageGround.RIVER_X, -BRIDGE_DECK_SINK, 0.0)
	bridge.add_child(_painted_model(BRIDGE_MODEL, BRIDGE_HEIGHT))
	group.add_child(bridge)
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
	fountain.add_child(_painted_model(FOUNTAIN_MODEL, FOUNTAIN_HEIGHT))
	group.add_child(fountain)


func _build_garden_walls() -> void:
	var group: Node3D = _group("GardenWalls")
	for i: int in GARDEN_WALLS.size():
		var spec: Vector3 = GARDEN_WALLS[i]
		var wall: StaticBody3D = StaticBody3D.new()
		wall.name = "GardenWall%d" % i
		var model: Node3D = _painted_model(WALL_MODEL, WALL_HEIGHT)
		var size: Vector3 = (model.transform * HeroBuilding.mesh_bounds(model)).size
		wall.add_child(model)
		wall.add_child(_box_shape(size, Vector3.UP * size.y * 0.5))
		wall.position = Vector3(spec.x, 0.0, spec.z)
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
	card.material = painted
	for i: int in HILLS.size():
		var hill: MeshInstance3D = MeshInstance3D.new()
		hill.name = "Hill%d" % i
		hill.mesh = card
		hill.position = HILLS[i]
		hill.scale.x = 1.0 if i % 2 == 0 else -1.0
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(hill)
		hills.append(hill)


func _build_benches() -> void:
	var group: Node3D = _group("Benches")
	for i: int in BENCHES.size():
		var spec: Vector4 = BENCHES[i]
		var bench: Node3D = KitModel.place("stall-bench", Vector3(spec.x, 0.0, spec.y), spec.z, spec.w)
		bench.name = "Bench%d" % i
		group.add_child(bench)
		benches.append(bench)


func _build_lanterns() -> void:
	var group: Node3D = _group("Lanterns")
	for spot: Vector3 in LANTERN_SPOTS + ROAD_LANTERN_SPOTS:
		var lantern: Node3D = KitModel.place("lantern", spot, 0.0, 1.3)
		lantern.name = "Lantern%d" % lanterns.size()
		group.add_child(lantern)
		lanterns.append(lantern)


func _build_market() -> void:
	var group: Node3D = _group("Market")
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


func _solid(model: Node3D, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = model.position
	body.rotation.y = model.rotation.y
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	body.add_child(model)
	body.add_child(_box_shape(size, Vector3.UP * size.y * 0.5))
	return body
