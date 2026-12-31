class_name MillStairs
extends RefCounted

const RISE: float = 3.0
const FOOT: float = -0.4
const TOP: float = 2.1
const EDGE: float = -1.6
const HATCH: Rect2 = Rect2(0.45, -2.75, 1.65, 1.15)
const STEPS: int = 12
const HEADROOM: float = 1.9
const RAIL_FROM: float = -0.02
const RAIL_TO: float = 1.25
const RAIL_HEIGHT: float = 0.85


static func climbing() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	var tread: float = (TOP - FOOT) / STEPS
	var middle: float = HATCH.get_center().y
	for i: int in STEPS:
		wood.board(Vector3(tread * 1.15, 0.06, HATCH.size.y - 0.08), Vector3(FOOT + (i + 0.5) * tread, (i + 1) * RISE / STEPS - 0.03, middle))
	for side: float in [HATCH.position.y + 0.04, EDGE - 0.02]:
		wood.beam(Vector3(FOOT - 0.1, 0.02, side), Vector3(TOP, RISE - 0.1, side), 0.12)
	for share: float in [0.0, 0.5, 1.0]:
		var foot: Vector3 = _beside_the_steps(lerpf(RAIL_FROM, RAIL_TO, share))
		wood.beam(foot, foot + Vector3.UP * RAIL_HEIGHT, 0.06)
	wood.beam(_beside_the_steps(RAIL_FROM) + Vector3.UP * RAIL_HEIGHT, _beside_the_steps(RAIL_TO) + Vector3.UP * RAIL_HEIGHT, 0.075)
	return wood.built("Stairs")


static func _beside_the_steps(x: float) -> Vector3:
	return Vector3(x, RISE * (x - FOOT) / (TOP - FOOT), EDGE)


static func floor_at(spot: Vector2, height: float) -> float:
	var is_high: bool = height > RISE * 0.5
	if spot.y > EDGE or spot.x < FOOT or spot.x > TOP:
		return RISE if is_high else 0.0
	if spot.x < HATCH.position.x and height > HEADROOM:
		return RISE
	return RISE * (spot.x - FOOT) / (TOP - FOOT)


static func is_climbing(spot: Vector2, height: float) -> bool:
	return spot.y < EDGE and height > 0.1 and height < RISE - 0.1
