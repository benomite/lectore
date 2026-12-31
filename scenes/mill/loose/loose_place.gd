class_name LoosePlace
extends RefCounted

const UNDER_A_DECK: float = 0.2
const DRY: float = -INF
const FEELS_THE_BED: float = 0.3
const EASES_OFF_THE_MUD: float = 0.06
const STOPS_THINGS: int = Solids.WALLS | Solids.FURNITURE | Solids.PASSERS_BY

var currents: MillCurrents

var _waters: MillWaters


func _init(waters: MillWaters) -> void:
	_waters = waters
	currents = MillCurrents.new(waters.works)


func ground_under(at: Vector3) -> float:
	var spot: Vector2 = Vector2(at.x, at.z)
	if MillIndoors.is_indoors(spot):
		return MillIndoors.floor_at(spot, at.y)
	var deck: float = MillRelief.walk_height_at(spot) + FrontDoor.step_at(spot)
	return deck if at.y > deck - UNDER_A_DECK else MillRelief.height_at(spot)


func water_level_at(spot: Vector2) -> float:
	if MillIndoors.is_indoors(spot):
		return DRY
	var level: float = _waters.level_at(spot)
	return level if level > MillRelief.height_at(spot) else DRY


func depth_at(spot: Vector2) -> float:
	return maxf(water_level_at(spot) - MillRelief.height_at(spot), 0.0)


func into_deeper_water(at: Vector2, way: Vector2) -> Vector2:
	var fall: Vector2 = Vector2(MillRelief.height_at(at - Vector2(FEELS_THE_BED, 0.0)) - MillRelief.height_at(at + Vector2(FEELS_THE_BED, 0.0)),
			MillRelief.height_at(at - Vector2(0.0, FEELS_THE_BED)) - MillRelief.height_at(at + Vector2(0.0, FEELS_THE_BED))).normalized()
	return way - fall * minf(way.dot(fall), 0.0) + fall * EASES_OFF_THE_MUD


func slope_at(at: Vector3) -> Vector3:
	var reach: float = 0.15
	return Vector3(ground_under(at - Vector3.RIGHT * reach) - ground_under(at + Vector3.RIGHT * reach), 0.0,
			ground_under(at - Vector3.BACK * reach) - ground_under(at + Vector3.BACK * reach)) / (reach * 2.0)


func obstacle_between(world: World3D, from: Vector3, to: Vector3) -> Dictionary:
	return world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, STOPS_THINGS))
