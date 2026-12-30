class_name BuildingPlot
extends RefCounted

var front: Vector2
var yaw: float
var footprint: Rect2


static func of(stand: Vector3, ground_taken: Rect2) -> BuildingPlot:
	var plot: BuildingPlot = BuildingPlot.new()
	plot.front = Vector2(stand.x, stand.y)
	plot.yaw = stand.z
	plot.footprint = ground_taken
	return plot


func distance_to(spot: Vector2) -> float:
	var seen_from_the_door: Vector2 = (spot - front).rotated(yaw)
	return seen_from_the_door.distance_to(seen_from_the_door.clamp(footprint.position, footprint.end))


func doorstep() -> Vector2:
	return front + Vector2(0.0, footprint.end.y).rotated(-yaw)
