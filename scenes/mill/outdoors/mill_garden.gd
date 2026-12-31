class_name MillGarden
extends Node3D

const LAVENDER: PackedScene = preload("res://assets/models/meshy/nature/lavande.glb")
const FLOWERS_COUNT: int = 260
const GRASS_COUNT: int = 5200
const REEDS_COUNT: int = 150
const WHEAT_COUNT: int = 700
const FARAWAY_COUNT: int = 90
const UNDER_A_WILLOW: float = 2.8
const CLEAR_OF_PATHS: float = 0.45
const PATCH_SIZE: float = 0.13
const TREES: Array[String] = ["Willows", "Lindens", "Poplars", "AppleTrees"]

var ground: MillGround
var trees: Dictionary = {}

var _chance: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(mill_ground: MillGround) -> void:
	ground = mill_ground
	_chance.seed = 1961


func _ready() -> void:
	for kind: String in TREES:
		_plant_trees(kind, VillagePlan.points(MillPlan.map["trees"][kind]))
	_plant_trees("Willows", PackedVector2Array([MillPlan.spot("willow")]), "OldWillow")
	_plant_trees("AppleTrees", PackedVector2Array([MillPlan.spot("apple_tree")]), "IslandTree")
	_flowers("Hydrangeas", VillageGarden.HYDRANGEA, 1.2)
	_flowers("Lavender", LAVENDER, 0.7)
	_show("Grass", GrassTuft.meadow(_wild_spots(GRASS_COUNT, -0.12), _chance))
	_show("Poppies", PaintedGroup.tufts(VillageGarden.POPPIES, 0.55, _wild_spots(FLOWERS_COUNT, 0.16), 0.07, _chance))
	_show("Reeds", PaintedGroup.tufts(VillageGarden.WHEAT, 1.15, _shore_spots(), 0.09, _chance))
	_show("Wheat", PaintedGroup.tufts(VillageGarden.WHEAT, 0.95, _wheat_field(), 0.1, _chance))
	_plant_the_countryside()


func is_under_a_willow(spot: Vector2) -> bool:
	for kind: String in ["Willows", "OldWillow"]:
		for stand: Vector3 in (trees[kind] as PaintedGroup).spots:
			if spot.distance_to(Vector2(stand.x, stand.z)) < UNDER_A_WILLOW:
				return true
	return false


func _plant_trees(kind: String, spots: PackedVector2Array, group_name: String = "") -> void:
	var planting: Dictionary = VillageGarden.TREES[kind]
	var stands: Array[Vector3] = []
	for spot: Vector2 in spots:
		stands.append(MillRelief.on_ground(spot))
	var trees_name: String = group_name if group_name != "" else kind
	var group: PaintedGroup = _show(trees_name, PaintedGroup.leafy(planting["species"], planting["height"], stands, planting["wind"], _chance))
	group.stop_the_postman(Solids.post(planting["trunk"]))
	if kind != "Willows":
		group.hide_what_is_behind(planting["crown"], planting["height"] * planting["branches_from"], planting["height"])
	trees[trees_name] = group


func _flowers(kind: String, model: PackedScene, height: float) -> void:
	var stands: Array[Vector3] = []
	for spot: Vector2 in VillagePlan.points(MillPlan.map["flowers"][kind]):
		stands.append(MillRelief.on_ground(spot))
	trees[kind] = _show(kind, PaintedGroup.grown(model, height, stands, 0.03, _chance))


func _wild_spots(count: int, only_above: float) -> Array[Vector3]:
	var patches: FastNoiseLite = FastNoiseLite.new()
	patches.seed = int(only_above * 100.0)
	patches.frequency = PATCH_SIZE
	var spots: Array[Vector3] = []
	while spots.size() < count:
		var spot: Vector2 = MillPlan.bounds.position + Vector2(_chance.randf(), _chance.randf()) * MillPlan.bounds.size
		if patches.get_noise_2dv(spot) > only_above and _is_free(spot):
			spots.append(MillRelief.on_ground(spot))
	return spots


func _shore_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	while spots.size() < REEDS_COUNT:
		var spot: Vector2 = MillPlan.bounds.position + Vector2(_chance.randf(), _chance.randf()) * MillPlan.bounds.size
		var shore: float = minf(absf(MillPlan.river.distance_to(spot) - 0.1), absf(MillPlan.distance_to_spillway(spot) - 0.3))
		if shore < 0.3 and spot.distance_to(MillPlan.bridge.middle) > 4.5 and ground.distance_to_path(spot) > 1.0 and MillPlan.distance_to_pond(spot) > 1.0:
			spots.append(MillRelief.on_ground(spot))
	return spots


func _wheat_field() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i: int in WHEAT_COUNT:
		var spot: Vector2 = Vector2(-4.5 + (i % 50) * 0.62, 22.6 + (i / 50) * 0.75) + Vector2(_chance.randf_range(-0.15, 0.15), _chance.randf_range(-0.12, 0.12))
		spots.append(MillRelief.on_ground(spot))
	return spots


func _plant_the_countryside() -> void:
	for kind: String in ["Lindens", "Poplars"]:
		var planting: Dictionary = VillageGarden.TREES[kind]
		var spots: Array[Vector3] = []
		while spots.size() < FARAWAY_COUNT / 2:
			var spot: Vector2 = Vector2.from_angle(_chance.randf() * TAU) * _chance.randf_range(34.0, 85.0)
			var is_on_the_road: bool = absf(spot.x + 7.0) < 5.0 and spot.y > 0.0
			if MillPlan.river.distance_to(spot) > 3.0 and not is_on_the_road and spot.distance_to(Vector2(-52, 40)) > 22.0 and not MillPlan.bounds.grow(1.5).has_point(spot):
				spots.append(MillRelief.on_ground(spot))
		_show("Faraway%s" % kind, PaintedGroup.leafy(planting["species"], float(planting["height"]) * 1.15, spots, 0.0, _chance))


func _is_free(spot: Vector2) -> bool:
	return ground.distance_to_path(spot) > CLEAR_OF_PATHS and MillPlan.distance_to_line(spot, MillPlan.enclosure[0]) > 0.4 and MillPlan.distance_to_water(spot) > 0.5 and not MillPlan.house_plot().grow(0.4).has_point(spot) \
			and MillPlan.distance_to_line(spot, MillPlan.headrace) > 1.2


func _show(kind: String, growth: PaintedGroup) -> PaintedGroup:
	growth.name = kind
	add_child(growth)
	return growth
