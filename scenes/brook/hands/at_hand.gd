class_name AtHand
extends RefCounted

var gap: float
var shown: Node3D
var act: Callable


static func of(thing: Node3D, how_far: float, what_happens: Callable) -> AtHand:
	var offer: AtHand = AtHand.new()
	offer.shown = thing
	offer.gap = how_far
	offer.act = what_happens
	return offer


static func flat(where: Vector3) -> Vector2:
	return Vector2(where.x, where.z)
