class_name VillagePlan
extends RefCounted

const VILLAGE: Rect2 = Rect2(-52.0, -34.0, 108.0, 80.0)
const HOUSES: Dictionary = {
	"PostOffice": Vector3(0.0, -10.0, 0.0),
	"HouseA": Vector3(9.2, -8.4, -0.42),
	"HouseB": Vector3(18.6, -4.4, 0.0),
	"HouseC": Vector3(10.0, 16.4, -0.08),
	"HouseD": Vector3(30.4, -4.8, -0.06),
	"HouseE": Vector3(-27.0, 16.4, 0.12),
	"HouseF": Vector3(-25.4, -3.9, 0.08),
}
const HOUSE_FOOTPRINTS: Dictionary = {
	"PostOffice": Rect2(-5.4, -2.8, 11.3, 4.6),
	"HouseA": Rect2(-1.7, -2.4, 3.2, 3.0),
	"HouseB": Rect2(-1.8, -2.9, 3.5, 4.1),
	"HouseC": Rect2(-2.1, -3.7, 4.2, 4.2),
	"HouseD": Rect2(-2.6, -4.9, 5.2, 5.5),
	"HouseE": Rect2(-2.8, -5.0, 5.6, 5.6),
	"HouseF": Rect2(-2.3, -4.2, 4.6, 4.7),
}
const STREET_WIDTH: float = 3.0
const CURVE_STEPS: int = 3
const STREETS: Dictionary = {
	"StreetWest": [Vector2(-7.0, 0.4), Vector2(-15.0, -0.6), Vector2(-24.0, 0.6), Vector2(-34.0, -0.4)],
	"StreetEast": [Vector2(7.0, 0.2), Vector2(15.0, -0.6), Vector2(24.0, 0.3), Vector2(32.0, -0.4), Vector2(41.0, 0.0), Vector2(43.6, 1.2)],
	"StreetSouth": [Vector2(0.4, 5.0), Vector2(-0.8, 12.6), Vector2(0.4, 20.2), Vector2(-0.4, 28.4)],
	"StreetGardens": [Vector2(0.4, 20.2), Vector2(8.6, 20.8), Vector2(17.4, 19.8)],
	"StreetFarm": [Vector2(0.4, 20.2), Vector2(-9.0, 19.4), Vector2(-18.0, 21.4), Vector2(-27.6, 20.6)],
	"PathChurch": [Vector2(-5.6, -5.6), Vector2(-7.0, -13.4), Vector2(0.0, -16.6), Vector2(10.6, -15.6)],
	"PathRiver": [Vector2(33.0, 0.4), Vector2(33.6, 7.0), Vector2(32.0, 13.6)],
	"PathShore": [Vector2(42.4, 0.6), Vector2(43.6, -5.0), Vector2(41.9, -10.5), Vector2(43.0, -16.0)],
}
const SQUARE: Array[Vector3] = [
	Vector3(0.0, -0.6, 7.6), Vector3(-5.4, 1.2, 5.4), Vector3(5.8, -0.8, 5.6), Vector3(0.6, -6.4, 4.4), Vector3(-1.0, 4.4, 4.0),
]
const SQUARE_CENTRE: Vector2 = Vector2.ZERO
const ROUNDED_CORNERS: float = 1.8

const RIVER_X: float = 38.0
const RIVER_HALF_WIDTH: float = 1.6
const RIVER_WIDENING: float = 0.9
const RIVER_SWING: float = 2.6
const RIVER_BEND: float = 0.12
const BRIDGE_CALM: float = 60.0
const RIVER_REACH: Vector2 = Vector2(-40.0, 60.0)
const POND: Rect2 = Rect2(-7.0, 30.5, 14.0, 6.5)


static func street(street_name: String) -> PackedVector2Array:
	var bends: Array = STREETS[street_name]
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in bends.size() - 1:
		var before: Vector2 = bends[maxi(i - 1, 0)]
		var after: Vector2 = bends[mini(i + 2, bends.size() - 1)]
		for step: int in CURVE_STEPS:
			line.append((bends[i] as Vector2).cubic_interpolate(bends[i + 1], before, after, float(step) / CURVE_STEPS))
	line.append(bends.back())
	return line


static func river_x_at(z: float) -> float:
	return RIVER_X + sin(z * RIVER_BEND) * RIVER_SWING * _away_from_the_bridge(z)


static func river_bounds() -> Rect2:
	var reach: float = RIVER_SWING + RIVER_HALF_WIDTH + RIVER_WIDENING
	return Rect2(RIVER_X - reach, RIVER_REACH.x, reach * 2.0, RIVER_REACH.y - RIVER_REACH.x)


static func river_half_width_at(z: float) -> float:
	return RIVER_HALF_WIDTH + RIVER_WIDENING * _away_from_the_bridge(z)


static func distance_to_water(spot: Vector2) -> float:
	return minf(distance_to_river(spot), distance_to_pond(spot))


static func distance_to_river(spot: Vector2) -> float:
	return absf(spot.x - river_x_at(spot.y)) - river_half_width_at(spot.y)


static func distance_to_pond(spot: Vector2) -> float:
	var half: Vector2 = POND.size * 0.5
	return (((spot - POND.get_center()) / half).length() - 1.0) * minf(half.x, half.y)


static func smooth_union(nearest: float, other: float) -> float:
	var blend: float = maxf(ROUNDED_CORNERS - absf(nearest - other), 0.0) / ROUNDED_CORNERS
	return minf(nearest, other) - blend * blend * ROUNDED_CORNERS * 0.25


static func _away_from_the_bridge(z: float) -> float:
	return z * z / (z * z + BRIDGE_CALM)
