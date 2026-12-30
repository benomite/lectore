class_name RiverCrossing
extends RefCounted

const BRIDGE: String = "bridge"
const STONES: String = "stones"
const HALF_SIZES: Dictionary = {BRIDGE: Vector2(3.3, 1.75), STONES: Vector2(3.4, 0.95)}
const DECK_TOP: float = 0.36
const DECK_FALL: float = 0.3
const STONE_TOP: float = -0.38

var middle: Vector2
var way: float
var kind: String


func _init(written: Dictionary) -> void:
	middle = Vector2(written["at"][0], written["at"][1])
	way = written["way"]
	kind = written["kind"]


func height_at(spot: Vector2) -> float:
	var from_the_middle: Vector2 = (spot - middle).rotated(-way).abs()
	var half: Vector2 = HALF_SIZES[kind]
	if from_the_middle.x > half.x or from_the_middle.y > half.y:
		return -INF
	if kind == STONES:
		return STONE_TOP
	var along: float = from_the_middle.x / half.x
	return DECK_TOP - DECK_FALL * along * along


func stand(height: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -way), Vector3(middle.x, height, middle.y))
