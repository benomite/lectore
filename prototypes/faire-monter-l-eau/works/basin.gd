class_name Basin
extends RefCounted
## Un bassin et la terre qu'il arrose. Ce qui a fleuri ne fane jamais.

const RADIUS: float = 1.15
const RIM: float = 0.45
const HOLDS: float = 6.0
const DRINKS: float = 0.9

var at: Vector3
var spring: float = 0.0
var thirst: float = 0.0
var volume: float = 0.0
var drunk: float = 0.0
var overflow: float = 0.0
var came_in: float = 0.0


func _init(where: Vector3, comes_from_the_ground: float, thirst_of_the_garden: float) -> void:
	at = where
	spring = comes_from_the_ground
	thirst = thirst_of_the_garden
	volume = HOLDS if spring > 0.0 else 0.0


func rim() -> Vector3:
	return at + Vector3.UP * RIM


func bloom() -> float:
	return 0.0 if thirst <= 0.0 else drunk / thirst


func live(delta: float) -> void:
	volume += (came_in + spring) * delta
	var drink: float = minf(minf(volume, DRINKS * delta), thirst - drunk)
	drunk += drink
	volume -= drink
	overflow = maxf(0.0, volume - HOLDS) / delta
	volume = minf(volume, HOLDS)
	came_in = 0.0
