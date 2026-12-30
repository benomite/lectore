class_name VillageGarden
extends Node3D

const HYDRANGEA: PackedScene = preload("res://assets/models/meshy/nature/hortensia.glb")
const POPPIES: Texture2D = preload("res://assets/art/nature/coquelicots_v1.png")
const LAVENDER: PackedScene = preload("res://assets/models/meshy/nature/lavande.glb")
const FLOWER_POTS: PackedScene = preload("res://assets/models/meshy/nature/pots_fleuris.glb")

const TREES: Dictionary = {
	"Lindens": {"species": LeafyTree.LINDEN, "height": 6.4, "wind": 0.10, "trunk": 0.45, "crown": 2.6, "branches_from": 0.22, "spots": [
		Vector2(-6.2, 7.9), Vector2(6.4, 7.7), Vector2(-23.4, -9.6), Vector2(12.2, -11.0), Vector2(-36.2, -9.6), Vector2(18.8, -10.4),
		Vector2(-30.6, -11.6), Vector2(27.6, -11.6), Vector2(-34.6, 10.4), Vector2(24.6, 8.0), Vector2(-34.8, 25.6), Vector2(27.6, 20.6),
		Vector2(-21.4, 27.6), Vector2(20.6, 28.6), Vector2(-13.0, 26.0),
	]},
	"Poplars": {"species": LeafyTree.POPLAR, "height": 9.0, "wind": 0.16, "trunk": 0.4, "crown": 1.7, "branches_from": 0.12, "spots": [
		Vector2(39.8, -21.6), Vector2(40.6, -25.0), Vector2(45.2, -19.4), Vector2(45.0, -12.2), Vector2(45.6, -7.0), Vector2(-37.6, 12.6),
		Vector2(-37.4, 15.6), Vector2(-37.2, 18.6), Vector2(-37.0, 21.6), Vector2(44.0, 14.6), Vector2(45.2, 19.4),
	]},
	"Willows": {"species": LeafyTree.WILLOW, "height": 6.0, "wind": 0.20, "trunk": 0.45, "crown": 2.8, "branches_from": 0.05, "spots": [
		Vector2(39.6, -13.4), Vector2(-9.8, 31.0), Vector2(9.6, 33.6), Vector2(34.4, 15.2), Vector2(43.4, 8.0), Vector2(36.4, 23.0),
	]},
	"AppleTrees": {"species": LeafyTree.APPLE_TREE, "height": 4.0, "wind": 0.06, "trunk": 0.35, "crown": 1.7, "branches_from": 0.22, "spots": [
		Vector2(-22.0, 7.2), Vector2(-18.0, 7.2), Vector2(-14.0, 7.2), Vector2(-10.0, 7.2), Vector2(-21.7, 11.0), Vector2(-17.7, 11.0),
		Vector2(-13.7, 11.0), Vector2(-9.7, 11.0), Vector2(-18.0, 14.8), Vector2(-14.0, 14.8), Vector2(-10.0, 14.8), Vector2(19.6, 12.6),
		Vector2(22.8, 15.4),
	]},
	"Hydrangeas": {"model": HYDRANGEA, "height": 1.3, "wind": 0.03, "trunk": 0.5, "spots": [
		Vector2(-13.0, -4.6), Vector2(16.4, -4.6), Vector2(6.6, -10.6), Vector2(20.9, -4.4), Vector2(-28.0, -4.4), Vector2(-22.8, -4.4),
		Vector2(7.0, 16.2), Vector2(13.2, 16.6), Vector2(25.2, -4.6), Vector2(-6.8, 15.0), Vector2(-7.4, 17.0), Vector2(-4.4, 22.6),
		Vector2(4.8, 23.6), Vector2(29.2, -5.6), Vector2(-32.8, -5.4), Vector2(-22.6, 15.6),
	]},
	"FlowerPots": {"model": FLOWER_POTS, "height": 0.95, "wind": 0.0, "trunk": 0.35, "spots": [
		Vector2(-4.7, -8.0), Vector2(5.0, -7.9), Vector2(-17.8, -3.4), Vector2(12.4, -4.0), Vector2(-9.6, 4.0), Vector2(10.4, 3.6),
		Vector2(-28.2, -3.2), Vector2(12.6, 17.4), Vector2(21.0, -3.4), Vector2(-23.6, 16.6),
	]},
}
const LAVENDER_FIELD: Rect2 = Rect2(17.6, -18.4, 11.6, 6.6)
const LAVENDER_ROW_GAP: float = 1.25
const LAVENDER_PLANT_GAP: float = 1.5
const LAVENDER_ROW_BEND: float = 0.9
const WHEAT: Texture2D = preload("res://assets/art/nature/ble_v1.png")
const WHEAT_FIELD: Rect2 = Rect2(-49.0, 9.0, 10.4, 14.0)
const WHEAT_GAP: float = 0.55
const WHEAT_ROW_GAP: float = 0.7
const MEADOW: Rect2 = Rect2(-46.0, -27.0, 96.0, 68.0)
const WILDFLOWER_COUNT: int = 460
const PATCH_SIZE: float = 0.11
const FLOWERS_GROW_ABOVE: float = 0.12
const GROVES: Rect2 = Rect2(-78.0, -62.0, 160.0, 126.0)
const GROVE_TREES: Dictionary = {"GroveLindens": [LeafyTree.LINDEN, 7.0, 90], "GrovePoplars": [LeafyTree.POPLAR, 9.5, 50]}
const GROVE_PATCH_SIZE: float = 0.045
const BEYOND_THE_EDGES: float = 4.0
const CLEAR_OF_PAVING: float = 0.55
const CLEAR_OF_WATER: float = 0.4
const FLOWERING_SEED: int = 8

var growths: Array[PaintedGroup] = []
var lavender: PaintedGroup


func grow(ground: VillageGround, houses: Array[Rect2]) -> void:
	var sizes: RandomNumberGenerator = RandomNumberGenerator.new()
	sizes.seed = FLOWERING_SEED
	for kind: String in TREES:
		var planting: Dictionary = TREES[kind]
		var spots: Array[Vector3] = []
		for spot: Vector2 in planting["spots"]:
			if _is_free(spot, ground, houses):
				spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
		var plants: PaintedGroup = _grow_or_plant(kind, planting, spots, sizes)
		plants.stop_the_postman(Solids.post(planting["trunk"]))
		if planting.has("crown"):
			plants.hide_what_is_behind(planting["crown"], planting["height"] * planting["branches_from"], planting["height"])
	lavender = _plant("Lavender", LAVENDER, 0.85, _lavender_rows(), 0.05, sizes)
	_show("Wheat", PaintedGroup.tufts(WHEAT, 1.0, _wheat_rows(sizes), 0.1, sizes))
	_plant_the_groves(houses, sizes)
	_show("Wildflowers", PaintedGroup.tufts(POPPIES, 0.62, _wildflower_spots(ground, houses, sizes), 0.07, sizes))


func _plant_the_groves(houses: Array[Rect2], sizes: RandomNumberGenerator) -> void:
	var walkable: Rect2 = MEADOW.grow(BEYOND_THE_EDGES)
	var patches: FastNoiseLite = _patches(GROVE_PATCH_SIZE)
	for kind: String in GROVE_TREES:
		var spots: Array[Vector3] = []
		while spots.size() < int(GROVE_TREES[kind][2]):
			var spot: Vector2 = GROVES.position + Vector2(sizes.randf(), sizes.randf()) * GROVES.size
			if not walkable.has_point(spot) and patches.get_noise_2dv(spot) > 0.0 and VillagePlan.distance_to_water(spot) > BEYOND_THE_EDGES and not _is_in_a_house(spot, houses):
				spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
		_show(kind, PaintedGroup.leafy(GROVE_TREES[kind][0], GROVE_TREES[kind][1], spots, 0.0, sizes))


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
	var half: Vector2 = LAVENDER_FIELD.size * 0.5
	for row: int in floori(LAVENDER_FIELD.size.y / LAVENDER_ROW_GAP):
		for plant: int in floori(LAVENDER_FIELD.size.x / LAVENDER_PLANT_GAP):
			var from_centre: Vector2 = Vector2(plant * LAVENDER_PLANT_GAP, row * LAVENDER_ROW_GAP) - half
			if (from_centre / half).length() <= 1.0:
				var bend: float = sin(from_centre.x * 0.45) * LAVENDER_ROW_BEND
				spots.append(VillageRelief.on_ground(Vector3(LAVENDER_FIELD.get_center().x + from_centre.x, 0.0, LAVENDER_FIELD.get_center().y + from_centre.y + bend)))
	return spots


static func _wheat_rows(chance: RandomNumberGenerator) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for row: int in floori(WHEAT_FIELD.size.y / WHEAT_ROW_GAP):
		for plant: int in floori(WHEAT_FIELD.size.x / WHEAT_GAP):
			var spot: Vector2 = WHEAT_FIELD.position + Vector2(plant * WHEAT_GAP, row * WHEAT_ROW_GAP + chance.randf_range(-0.12, 0.12))
			spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
	return spots


static func _wildflower_spots(ground: VillageGround, houses: Array[Rect2], chance: RandomNumberGenerator) -> Array[Vector3]:
	var patches: FastNoiseLite = _patches(PATCH_SIZE)
	var spots: Array[Vector3] = []
	while spots.size() < WILDFLOWER_COUNT:
		var spot: Vector2 = MEADOW.position + Vector2(chance.randf(), chance.randf()) * MEADOW.size
		if patches.get_noise_2dv(spot) > FLOWERS_GROW_ABOVE and _is_free(spot, ground, houses) and not LAVENDER_FIELD.grow(1.0).has_point(spot) and not WHEAT_FIELD.has_point(spot):
			spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
	return spots


static func _is_free(spot: Vector2, ground: VillageGround, houses: Array[Rect2]) -> bool:
	return ground.distance_to_paving(spot) > CLEAR_OF_PAVING and VillagePlan.distance_to_water(spot) > CLEAR_OF_WATER \
			and not _is_in_a_house(spot, houses)


static func _is_in_a_house(spot: Vector2, houses: Array[Rect2]) -> bool:
	return houses.any(func(house: Rect2) -> bool: return house.has_point(spot))
