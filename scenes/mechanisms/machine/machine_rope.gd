class_name MachineRope
extends RefCounted

const LONGEST: float = 6.5
const MOST_ASKEW: float = 0.75

var from: MachinePart
var to: MachinePart
var pulled: PullPoint


static func belt(one: MachinePart, other: MachinePart) -> MachineRope:
	var rope: MachineRope = MachineRope.new()
	rope.from = one
	rope.to = other
	return rope


static func tug(crank: MachinePart, point: PullPoint) -> MachineRope:
	var rope: MachineRope = MachineRope.new()
	rope.from = crank
	rope.pulled = point
	return rope


static func between(one: Variant, other: Variant) -> MachineRope:
	if one is PullPoint:
		return null if other is PullPoint else between(other, one)
	var first: MachinePart = one
	if other is PullPoint:
		return tug(first, other) if first.kind == MachinePart.CRANK and _runs_true(first, place_of(other)) else null
	var second: MachinePart = other
	var are_pulleys: bool = first != second and first.kind == MachinePart.PULLEY and second.kind == MachinePart.PULLEY
	return belt(first, second) if are_pulleys and _runs_true(first, second.spot) and _runs_true(second, first.spot) else null


static func _runs_true(part: MachinePart, toward: Vector2) -> bool:
	return absf(part.spot.direction_to(toward).dot(part.axis)) < MOST_ASKEW and part.spot.distance_to(toward) < LONGEST


static func place_of(end: Variant) -> Vector2:
	return (end as PullPoint).spot if end is PullPoint else (end as MachinePart).spot


func other_end() -> Variant:
	return pulled if pulled != null else to


func length() -> float:
	return place_of(from).distance_to(place_of(other_end()))


func holds(end: Variant) -> bool:
	return is_same(from, end) or is_same(other_end(), end)
