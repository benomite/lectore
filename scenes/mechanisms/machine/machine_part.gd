class_name MachinePart
extends RefCounted

const AXLE_HEIGHT: float = 0.95
const SHAFT: StringName = &"shaft"
const BIG_COG: StringName = &"big_cog"
const SMALL_COG: StringName = &"small_cog"
const PULLEY: StringName = &"pulley"
const CRANK: StringName = &"crank"
const STUB: StringName = &"stub"
const KINDS: Dictionary = {
	SHAFT: {"half_length": 1.0, "reach": 0.1, "teeth": 0},
	STUB: {"half_length": 0.5, "reach": 0.1, "teeth": 0},
	BIG_COG: {"half_length": 0.125, "reach": 0.75, "teeth": 24},
	SMALL_COG: {"half_length": 0.125, "reach": 0.25, "teeth": 8},
	PULLEY: {"half_length": 0.125, "reach": 0.34, "teeth": 0},
	CRANK: {"half_length": 0.125, "reach": 0.34, "teeth": 0},
}

var kind: StringName
var spot: Vector2
var axis: Vector2
var weight: float = 0.0
var ratio: float = 0.0
var angle: float = 0.0


static func of(what: StringName, where: Vector2, along: Vector2) -> MachinePart:
	var part: MachinePart = MachinePart.new()
	part.kind = what
	part.spot = where
	part.axis = along.abs()
	return part


static func fixed(where: Vector2, along: Vector2, heavy: float = 0.0) -> MachinePart:
	var part: MachinePart = MachinePart.of(STUB, where, along)
	part.weight = heavy
	return part


func half_length() -> float:
	return KINDS[kind]["half_length"]


func reach() -> float:
	return KINDS[kind]["reach"]


func teeth() -> int:
	return KINDS[kind]["teeth"]


func is_toothed() -> bool:
	return teeth() > 0


func across() -> Vector2:
	return Vector2(-axis.y, axis.x)


func is_turning() -> bool:
	return ratio != 0.0


func standing() -> Transform3D:
	var along: Vector3 = Vector3(axis.x, 0.0, axis.y)
	return Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(spot.x, AXLE_HEIGHT, spot.y))


func footprint(shrink: Vector2 = Vector2.ZERO) -> Rect2:
	var half: Vector2 = axis * maxf(half_length() - shrink.x, 0.02) + across().abs() * maxf(reach() - shrink.y, 0.05)
	return Rect2(spot - half, half * 2.0)
