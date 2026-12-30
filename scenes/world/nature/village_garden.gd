class_name VillageGarden
extends Node3D

const HYDRANGEA: PackedScene = preload("res://assets/models/meshy/nature/hortensia.glb")
const POPPIES: Texture2D = preload("res://assets/art/nature/coquelicots_v1.png")
const LAVENDER: PackedScene = preload("res://assets/models/meshy/nature/lavande.glb")
const FLOWER_POTS: PackedScene = preload("res://assets/models/meshy/nature/pots_fleuris.glb")

const TREES: Dictionary = {
	"Lindens": {"species": LeafyTree.LINDEN, "height": 6.4, "wind": 0.10, "trunk": 0.45, "crown": 2.6, "branches_from": 0.22},
	"Poplars": {"species": LeafyTree.POPLAR, "height": 9.0, "wind": 0.16, "trunk": 0.4, "crown": 1.7, "branches_from": 0.12},
	"Willows": {"species": LeafyTree.WILLOW, "height": 6.0, "wind": 0.20, "trunk": 0.45, "crown": 2.8, "branches_from": 0.05},
	"AppleTrees": {"species": LeafyTree.APPLE_TREE, "height": 4.0, "wind": 0.06, "trunk": 0.35, "crown": 1.7, "branches_from": 0.22},
	"WoodLindens": {"species": LeafyTree.LINDEN, "height": 7.0, "wind": 0.0, "trunk": 0.45, "crown": 2.8, "branches_from": 0.22, "square_metres_each": 26.0},
	"WoodPoplars": {"species": LeafyTree.POPLAR, "height": 9.5, "wind": 0.0, "trunk": 0.4, "crown": 1.8, "branches_from": 0.12, "square_metres_each": 55.0},
	"Hydrangeas": {"model": HYDRANGEA, "height": 1.3, "wind": 0.03, "trunk": 0.5},
	"FlowerPots": {"model": FLOWER_POTS, "height": 0.95, "wind": 0.0, "trunk": 0.35},
}
const LAVENDER_ROW_GAP: float = 1.25
const LAVENDER_PLANT_GAP: float = 1.5
const LAVENDER_ROW_BEND: float = 0.9
const WHEAT: Texture2D = preload("res://assets/art/nature/ble_v1.png")
const WHEAT_GAP: float = 0.55
const WHEAT_ROW_GAP: float = 0.7
const WILDFLOWER_COUNT: int = 460
const PATCH_SIZE: float = 0.11
const FLOWERS_GROW_ABOVE: float = 0.12
const FARAWAY_TREES: Dictionary = {"FarawayLindens": [LeafyTree.LINDEN, 7.0, 45], "FarawayPoplars": [LeafyTree.POPLAR, 9.5, 25]}
const FARAWAY_PATCH_SIZE: float = 0.045
const FARAWAY_REACH: float = 22.0
const ORCHARD_TREES: Vector2i = Vector2i(5, 3)
const ORCHARD_HEDGE: Vector2 = Vector2(2.0, 2.4)
const BETWEEN_TWO_TRUNKS: float = 3.2
const CLEAR_OF_A_HOUSE: float = 2.0
const CLEAR_OF_PAVING: float = 0.55
const CLEAR_OF_WATER: float = 0.4
const FLOWERING_SEED: int = 8

static var lavender_field: Rect2 = VillagePlan.field("Lavender")
static var wheat_field: Rect2 = VillagePlan.field("Wheat")

var growths: Array[PaintedGroup] = []
var lavender: PaintedGroup


func grow(ground: VillageGround, houses: Array[Rect2]) -> void:
	var sizes: RandomNumberGenerator = RandomNumberGenerator.new()
	sizes.seed = FLOWERING_SEED
	for kind: String in TREES:
		var planting: Dictionary = TREES[kind]
		var spots: Array[Vector3] = []
		for spot: Vector2 in _planned_spots(kind, planting, ground, houses, sizes):
			if _is_free(spot, ground, houses):
				spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
		var plants: PaintedGroup = _grow_or_plant(kind, planting, spots, sizes)
		plants.stop_the_postman(Solids.post(planting["trunk"]))
		if planting.has("crown"):
			plants.hide_what_is_behind(planting["crown"], planting["height"] * planting["branches_from"], planting["height"])
	lavender = _plant("Lavender", LAVENDER, 0.85, _lavender_rows(), 0.05, sizes)
	_show("Wheat", PaintedGroup.tufts(WHEAT, 1.0, _wheat_rows(sizes), 0.1, sizes))
	_plant_the_faraway_trees(houses, sizes)
	_show("Wildflowers", PaintedGroup.tufts(POPPIES, 0.62, _wildflower_spots(ground, houses, sizes), 0.07, sizes))


static func _planned_spots(kind: String, planting: Dictionary, ground: VillageGround, houses: Array[Rect2], chance: RandomNumberGenerator) -> PackedVector2Array:
	if planting.has("square_metres_each"):
		return _spots_in_the_woods(planting, ground, houses, chance)
	if kind == "AppleTrees":
		return _orchard_rows()
	return VillagePlan.points(VillagePlan.map["trees"][kind] if planting.has("species") else VillagePlan.map["flowers"][kind])


static func _orchard_rows() -> PackedVector2Array:
	var orchard: Rect2 = VillagePlan.field("Orchard")
	var planted: Rect2 = Rect2(orchard.position + ORCHARD_HEDGE, orchard.size - ORCHARD_HEDGE * 2.0)
	var spots: PackedVector2Array = PackedVector2Array()
	for row: int in ORCHARD_TREES.y:
		for tree: int in ORCHARD_TREES.x:
			spots.append(planted.position + planted.size * Vector2(tree, row) / Vector2(ORCHARD_TREES - Vector2i.ONE))
	return spots


static func _spots_in_the_woods(planting: Dictionary, ground: VillageGround, houses: Array[Rect2], chance: RandomNumberGenerator) -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	for wood: Vector3 in VillagePlan.spots(VillagePlan.map["woods"]):
		for tree: int in floori(PI * wood.z * wood.z / float(planting["square_metres_each"])):
			var spot: Vector2 = Vector2(wood.x, wood.y) + Vector2.from_angle(chance.randf() * TAU) * wood.z * sqrt(chance.randf())
			var is_alone: bool = Array(spots).all(func(other: Vector2) -> bool: return other.distance_to(spot) > BETWEEN_TWO_TRUNKS)
			if is_alone and ground.distance_to_paving(spot) > planting["crown"] and VillagePlan.distance_to_water(spot) > CLEAR_OF_A_HOUSE and not _is_in_a_house(spot, houses, CLEAR_OF_A_HOUSE):
				spots.append(spot)
	return spots


func _plant_the_faraway_trees(houses: Array[Rect2], sizes: RandomNumberGenerator) -> void:
	var countryside: Rect2 = VillagePlan.bounds.grow(FARAWAY_REACH)
	var patches: FastNoiseLite = _patches(FARAWAY_PATCH_SIZE)
	for kind: String in FARAWAY_TREES:
		var spots: Array[Vector3] = []
		while spots.size() < int(FARAWAY_TREES[kind][2]):
			var spot: Vector2 = countryside.position + Vector2(sizes.randf(), sizes.randf()) * countryside.size
			if not VillagePlan.bounds.has_point(spot) and patches.get_noise_2dv(spot) > 0.0 and VillagePlan.distance_to_water(spot) > CLEAR_OF_A_HOUSE and not _is_in_a_house(spot, houses, CLEAR_OF_A_HOUSE):
				spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
		_show(kind, PaintedGroup.leafy(FARAWAY_TREES[kind][0], FARAWAY_TREES[kind][1], spots, 0.0, sizes))


static func _patches(size: float) -> FastNoiseLite:
	var patches: FastNoiseLite = FastNoiseLite.new()
	patches.seed = FLOWERING_SEED
	patches.frequency = size
	return patches


func _grow_or_plant(kind: String, planting: Dictionary, spots: Array[Vector3], sizes: RandomNumberGenerator) -> PaintedGroup:
	if planting.has("species"):
		return _show(kind, PaintedGroup.leafy(planting["species"], planting["height"], spots, planting["wind"], sizes))
	return _plant(kind, planting["model"], planting["height"], spots, planting["wind"], sizes)


func _plant(kind: String, model: PackedScene, height: float, spots: Array[Vector3], wind: float, sizes: RandomNumberGenerator) -> PaintedGroup:
	return _show(kind, PaintedGroup.grown(model, height, spots, wind, sizes))


func _show(kind: String, growth: PaintedGroup) -> PaintedGroup:
	growth.name = kind
	add_child(growth)
	growths.append(growth)
	return growth


static func _lavender_rows() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var half: Vector2 = lavender_field.size * 0.5
	for row: int in floori(lavender_field.size.y / LAVENDER_ROW_GAP):
		for plant: int in floori(lavender_field.size.x / LAVENDER_PLANT_GAP):
			var from_centre: Vector2 = Vector2(plant * LAVENDER_PLANT_GAP, row * LAVENDER_ROW_GAP) - half
			if (from_centre / half).length() <= 1.0:
				var bend: float = sin(from_centre.x * 0.45) * LAVENDER_ROW_BEND
				spots.append(VillageRelief.on_ground(Vector3(lavender_field.get_center().x + from_centre.x, 0.0, lavender_field.get_center().y + from_centre.y + bend)))
	return spots


static func _wheat_rows(chance: RandomNumberGenerator) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for row: int in floori(wheat_field.size.y / WHEAT_ROW_GAP):
		for plant: int in floori(wheat_field.size.x / WHEAT_GAP):
			var spot: Vector2 = wheat_field.position + Vector2(plant * WHEAT_GAP, row * WHEAT_ROW_GAP + chance.randf_range(-0.12, 0.12))
			spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
	return spots


static func _wildflower_spots(ground: VillageGround, houses: Array[Rect2], chance: RandomNumberGenerator) -> Array[Vector3]:
	var patches: FastNoiseLite = _patches(PATCH_SIZE)
	var spots: Array[Vector3] = []
	while spots.size() < WILDFLOWER_COUNT:
		var spot: Vector2 = VillagePlan.edges.position + Vector2(chance.randf(), chance.randf()) * VillagePlan.edges.size
		if patches.get_noise_2dv(spot) > FLOWERS_GROW_ABOVE and _is_free(spot, ground, houses) and not lavender_field.grow(1.0).has_point(spot) and not wheat_field.has_point(spot):
			spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
	return spots


static func _is_free(spot: Vector2, ground: VillageGround, houses: Array[Rect2]) -> bool:
	return ground.distance_to_paving(spot) > CLEAR_OF_PAVING and VillagePlan.distance_to_water(spot) > CLEAR_OF_WATER \
			and not _is_in_a_house(spot, houses)


static func _is_in_a_house(spot: Vector2, houses: Array[Rect2], room: float = 0.0) -> bool:
	return houses.any(func(house: Rect2) -> bool: return house.grow(room).has_point(spot))
