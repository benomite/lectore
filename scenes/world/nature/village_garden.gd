class_name VillageGarden
extends Node3D

const LINDEN: PackedScene = preload("res://assets/models/meshy/nature/tilleul.glb")
const POPLAR: PackedScene = preload("res://assets/models/meshy/nature/peuplier.glb")
const WILLOW: PackedScene = preload("res://assets/models/meshy/nature/saule.glb")
const APPLE_TREE: PackedScene = preload("res://assets/models/meshy/nature/pommier.glb")
const HYDRANGEA: PackedScene = preload("res://assets/models/meshy/nature/hortensia.glb")
const POPPIES: Texture2D = preload("res://assets/art/nature/coquelicots_v1.png")
const LAVENDER: PackedScene = preload("res://assets/models/meshy/nature/lavande.glb")
const FLOWER_POTS: PackedScene = preload("res://assets/models/meshy/nature/pots_fleuris.glb")

const TREES: Dictionary = {
	"Lindens": {"model": LINDEN, "height": 6.4, "wind": 0.10, "trunk": 0.45, "crown": 2.6, "branches_from": 0.22, "spots": [
		Vector2(-5.6, -14.2), Vector2(5.4, -13.2), Vector2(-12.4, -10.4), Vector2(12.3, -10.6), Vector2(-26.8, -20.6),
		Vector2(24.4, -10.8), Vector2(-37.0, -10.4), Vector2(-29.0, 17.4), Vector2(29.4, 16.4), Vector2(-31.4, 7.6),
		Vector2(27.0, 7.4), Vector2(-34.2, 10.6), Vector2(-8.4, -17.0), Vector2(8.2, -17.6), Vector2(30.4, 9.6), Vector2(-17.6, 24.8), Vector2(18.4, 26.0),
	]},
	"Poplars": {"model": POPLAR, "height": 9.0, "wind": 0.16, "trunk": 0.4, "crown": 1.7, "branches_from": 0.12, "spots": [
		Vector2(39.8, -21.6), Vector2(40.6, -25.0), Vector2(45.2, -19.4), Vector2(45.0, -12.2), Vector2(45.6, -7.0),
		Vector2(17.4, -19.6), Vector2(19.8, -22.4), Vector2(-33.4, -19.6), Vector2(-35.6, -22.0), Vector2(44.0, 14.6), Vector2(45.2, 19.4),
	]},
	"Willows": {"model": WILLOW, "height": 6.0, "wind": 0.20, "trunk": 0.45, "crown": 2.8, "branches_from": 0.05, "spots": [
		Vector2(39.6, -13.4), Vector2(-9.8, 31.0), Vector2(9.6, 33.6), Vector2(35.0, 12.6), Vector2(43.4, 8.0), Vector2(36.4, 23.0),
	]},
	"AppleTrees": {"model": APPLE_TREE, "height": 4.0, "wind": 0.06, "trunk": 0.35, "crown": 1.7, "branches_from": 0.22, "spots": [
		Vector2(-17.6, 9.2), Vector2(-22.6, 7.4), Vector2(17.2, 8.6), Vector2(21.8, 7.0), Vector2(-26.4, 10.8), Vector2(24.4, 10.4),
		Vector2(25.6, 20.4), Vector2(28.6, 22.6), Vector2(25.0, 24.6), Vector2(-26.4, 20.2), Vector2(-29.6, 23.4),
	]},
	"Hydrangeas": {"model": HYDRANGEA, "height": 1.3, "wind": 0.03, "trunk": 0.5, "spots": [
		Vector2(-13.2, -6.0), Vector2(18.8, -6.0), Vector2(6.2, -10.8), Vector2(-5.6, -10.0), Vector2(-25.8, -3.4),
		Vector2(-9.9, 14.0), Vector2(10.2, 13.6), Vector2(25.6, -5.4), Vector2(-17.0, 12.4), Vector2(18.2, 13.0),
		Vector2(-11.8, -8.0), Vector2(12.2, -7.6), Vector2(-4.0, 21.0), Vector2(4.6, 24.8), Vector2(33.8, 6.4), Vector2(-33.0, -7.6),
	]},
	"FlowerPots": {"model": FLOWER_POTS, "height": 0.95, "wind": 0.0, "trunk": 0.35, "spots": [
		Vector2(-4.7, -8.0), Vector2(5.0, -7.9), Vector2(-14.6, -5.6), Vector2(13.2, -5.4), Vector2(-9.6, 4.0),
		Vector2(10.4, 3.6), Vector2(-27.0, -2.2), Vector2(-11.0, 15.4), Vector2(12.2, 15.6), Vector2(25.8, -4.4),
	]},
}
const LAVENDER_FIELD: Rect2 = Rect2(17.6, -18.4, 11.6, 6.6)
const LAVENDER_ROW_GAP: float = 1.25
const LAVENDER_PLANT_GAP: float = 1.5
const LAVENDER_ROW_BEND: float = 0.9
const MEADOW: Rect2 = Rect2(-46.0, -27.0, 96.0, 68.0)
const WILDFLOWER_COUNT: int = 460
const PATCH_SIZE: float = 0.11
const FLOWERS_GROW_ABOVE: float = 0.12
const GROVES: Rect2 = Rect2(-78.0, -62.0, 160.0, 126.0)
const GROVE_TREES: Dictionary = {"GroveLindens": [LINDEN, 7.0, 90], "GrovePoplars": [POPLAR, 9.5, 50]}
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
		var plants: PaintedGroup = _plant(kind, planting["model"], planting["height"], spots, planting["wind"], sizes)
		plants.stop_the_postman(Solids.post(planting["trunk"]))
		if planting.has("crown"):
			plants.hide_what_is_behind(planting["crown"], planting["height"] * planting["branches_from"], planting["height"])
	lavender = _plant("Lavender", LAVENDER, 0.85, _lavender_rows(), 0.05, sizes)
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
		_plant(kind, GROVE_TREES[kind][0], GROVE_TREES[kind][1], spots, 0.0, sizes)


static func _patches(size: float) -> FastNoiseLite:
	var patches: FastNoiseLite = FastNoiseLite.new()
	patches.seed = FLOWERING_SEED
	patches.frequency = size
	return patches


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


static func _wildflower_spots(ground: VillageGround, houses: Array[Rect2], chance: RandomNumberGenerator) -> Array[Vector3]:
	var patches: FastNoiseLite = _patches(PATCH_SIZE)
	var spots: Array[Vector3] = []
	while spots.size() < WILDFLOWER_COUNT:
		var spot: Vector2 = MEADOW.position + Vector2(chance.randf(), chance.randf()) * MEADOW.size
		if patches.get_noise_2dv(spot) > FLOWERS_GROW_ABOVE and _is_free(spot, ground, houses) and not LAVENDER_FIELD.grow(1.0).has_point(spot):
			spots.append(VillageRelief.on_ground(Vector3(spot.x, 0.0, spot.y)))
	return spots


static func _is_free(spot: Vector2, ground: VillageGround, houses: Array[Rect2]) -> bool:
	return ground.distance_to_paving(spot) > CLEAR_OF_PAVING and VillagePlan.distance_to_water(spot) > CLEAR_OF_WATER \
			and not _is_in_a_house(spot, houses)


static func _is_in_a_house(spot: Vector2, houses: Array[Rect2]) -> bool:
	return houses.any(func(house: Rect2) -> bool: return house.has_point(spot))
