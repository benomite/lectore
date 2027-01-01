class_name PullPoint
extends RefCounted

var spot: Vector2
var height: float
var weight: float
var pulled: float = 0.0


static func at(where: Vector2, how_high: float, heavy: float) -> PullPoint:
	var point: PullPoint = PullPoint.new()
	point.spot = where
	point.height = how_high
	point.weight = heavy
	return point
