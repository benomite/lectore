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
	"Lindens": {"model": LINDEN, "height": 6.4, "wind": 0.10, "spots": [
		Vector3(-5.2, 0.0, -13.5), Vector3(4.8, 0.0, -14.0), Vector3(-12.4, 0.0, -9.5), Vector3(11.6, 0.0, -9.0),
		Vector3(-24.5, 0.0, -20.0), Vector3(25.5, 0.0, -9.5), Vector3(-36.5, 0.0, -9.0), Vector3(-9.8, 0.0, 9.6),
		Vector3(9.8, 0.0, 9.6), Vector3(-30.0, 0.0, 9.0), Vector3(27.5, 0.0, 9.0),
	]},
	"Poplars": {"model": POPLAR, "height": 9.0, "wind": 0.16, "spots": [
		Vector3(35.0, 0.0, -20.0), Vector3(36.0, 0.0, -24.0), Vector3(43.5, 0.0, -18.0), Vector3(42.4, 0.0, -10.0),
		Vector3(44.6, 0.0, -5.0), Vector3(18.5, 0.0, -19.0), Vector3(21.0, 0.0, -21.0), Vector3(-32.0, 0.0, -21.0),
	]},
	"Willows": {"model": WILLOW, "height": 6.0, "wind": 0.20, "spots": [
		Vector3(34.6, 0.0, -10.5), Vector3(-9.6, 0.0, 31.5), Vector3(9.8, 0.0, 32.0), Vector3(34.4, 0.0, 12.0),
	]},
	"AppleTrees": {"model": APPLE_TREE, "height": 4.0, "wind": 0.06, "spots": [
		Vector3(-18.6, 0.0, 9.4), Vector3(-22.0, 0.0, 8.4), Vector3(17.8, 0.0, 9.2), Vector3(21.4, 0.0, 8.2),
		Vector3(-25.0, 0.0, 12.4), Vector3(24.8, 0.0, 12.2),
	]},
	"Hydrangeas": {"model": HYDRANGEA, "height": 1.3, "wind": 0.03, "spots": [
		Vector3(-13.6, 0.0, -4.9), Vector3(18.6, 0.0, -5.2), Vector3(8.4, 0.0, -10.6), Vector3(-5.0, 0.0, -9.6),
		Vector3(-24.6, 0.0, -4.4), Vector3(-9.2, 0.0, 15.3), Vector3(9.4, 0.0, 15.2), Vector3(26.4, 0.0, -4.2),
		Vector3(-16.6, 0.0, 15.2), Vector3(17.0, 0.0, 15.0), Vector3(-10.9, 0.0, -6.9), Vector3(10.9, 0.0, -6.9),
	]},
	"FlowerPots": {"model": FLOWER_POTS, "height": 0.95, "wind": 0.0, "spots": [
		Vector3(-6.2, 0.0, -7.2), Vector3(6.3, 0.0, -7.2), Vector3(-15.0, 0.0, -4.0), Vector3(13.2, 0.0, -4.0),
		Vector3(-10.6, 0.0, 5.6), Vector3(10.6, 0.0, 5.4), Vector3(-26.0, 0.0, -4.0), Vector3(-11.0, 0.0, 16.0), Vector3(15.2, 0.0, 15.9),
	]},
}
const LAVENDER_FIELD: Rect2 = Rect2(20.0, -20.0, 12.0, 8.0)
const LAVENDER_ROW_GAP: float = 1.35
const LAVENDER_PLANT_GAP: float = 1.7
const MEADOW: Rect2 = Rect2(-46.0, -27.0, 96.0, 68.0)
const WILDFLOWER_COUNT: int = 460
const CLEAR_OF_PAVING: float = 0.55
const CLEAR_OF_WATER: float = 0.4
const FLOWERING_SEED: int = 8

var growths: Array[PaintedGroup] = []


func grow(ground: VillageGround, houses: Array[Rect2]) -> void:
	var sizes: RandomNumberGenerator = RandomNumberGenerator.new()
	sizes.seed = FLOWERING_SEED
	for kind: String in TREES:
		var planting: Dictionary = TREES[kind]
		var spots: Array[Vector3] = []
		spots.assign(planting["spots"])
		_plant(kind, planting["model"], planting["height"], spots, planting["wind"], sizes)
	_plant("Lavender", LAVENDER, 0.85, _lavender_rows(), 0.05, sizes)
	_show("Wildflowers", PaintedGroup.tufts(POPPIES, 0.62, _wildflower_spots(ground, houses, sizes), 0.07, sizes))


func _plant(kind: String, model: PackedScene, height: float, spots: Array[Vector3], wind: float, sizes: RandomNumberGenerator) -> void:
	_show(kind, PaintedGroup.grown(model, height, spots, wind, sizes))


func _show(kind: String, growth: PaintedGroup) -> void:
	growth.name = kind
	add_child(growth)
	growths.append(growth)


static func _lavender_rows() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for row: int in floori(LAVENDER_FIELD.size.y / LAVENDER_ROW_GAP):
		for plant: int in floori(LAVENDER_FIELD.size.x / LAVENDER_PLANT_GAP):
			spots.append(Vector3(LAVENDER_FIELD.position.x + plant * LAVENDER_PLANT_GAP, 0.0, LAVENDER_FIELD.position.y + row * LAVENDER_ROW_GAP))
	return spots


static func _wildflower_spots(ground: VillageGround, houses: Array[Rect2], chance: RandomNumberGenerator) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	while spots.size() < WILDFLOWER_COUNT:
		var spot: Vector2 = MEADOW.position + Vector2(chance.randf(), chance.randf()) * MEADOW.size
		if ground.distance_to_paving(spot) > CLEAR_OF_PAVING and VillageGround.distance_to_water(spot) > CLEAR_OF_WATER \
				and not LAVENDER_FIELD.grow(1.0).has_point(spot) and not _is_in_a_house(spot, houses):
			spots.append(Vector3(spot.x, 0.0, spot.y))
	return spots


static func _is_in_a_house(spot: Vector2, houses: Array[Rect2]) -> bool:
	return houses.any(func(house: Rect2) -> bool: return house.has_point(spot))
