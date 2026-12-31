class_name MillStairs
extends RefCounted

const RISE: float = 3.0
const FOOT: float = -0.75
const TOP: float = 2.1
const EDGE: float = -1.8
const HATCH: Rect2 = Rect2(0.3, -2.75, 1.8, 0.95)
const STEPS: int = 12
const HEADROOM: float = 1.9


static func climbing() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	var tread: float = (TOP - FOOT) / STEPS
	var middle: float = HATCH.get_center().y
	for i: int in STEPS:
		wood.board(Vector3(tread * 1.15, 0.06, HATCH.size.y - 0.08), Vector3(FOOT + (i + 0.5) * tread, (i + 1) * RISE / STEPS - 0.03, middle))
	for side: float in [HATCH.position.y + 0.04, EDGE - 0.02]:
		wood.beam(Vector3(FOOT - 0.1, 0.02, side), Vector3(TOP, RISE - 0.1, side), 0.12)
	return wood.built("Stairs")


static func floor_at(spot: Vector2, height: float) -> float:
	var is_high: bool = height > RISE * 0.5
	if spot.y > EDGE or spot.x < FOOT or spot.x > TOP:
		return RISE if is_high else 0.0
	if spot.x < HATCH.position.x and height > HEADROOM:
		return RISE
	return RISE * (spot.x - FOOT) / (TOP - FOOT)


static func is_climbing(spot: Vector2, height: float) -> bool:
	return spot.y < EDGE and height > 0.1 and height < RISE - 0.1
