class_name VillageGround
extends RefCounted

const SHADER: Shader = preload("res://shaders/village_ground.gdshader")
const GRASS: Texture2D = preload("res://assets/art/faces/ground_grass_v1.png")
const COBBLES: Texture2D = preload("res://assets/art/faces/ground_cobbles_v1.png")
const MOST_LANES: int = 96
const DOORSTEP_HALF_WIDTH: float = 0.8

var lanes: Array[Vector4] = []
var half_widths: PackedFloat32Array = PackedFloat32Array()
var ways: PackedInt32Array = PackedInt32Array()


func _init(doors: Array[Vector3]) -> void:
	for street_name: String in VillagePlan.STREETS:
		_add_way(VillagePlan.street(street_name), VillagePlan.STREET_WIDTH * 0.5)
	var streets: Array[Vector4] = lanes.duplicate()
	for door: Vector3 in doors:
		var step: Vector2 = Vector2(door.x, door.z)
		_add_way([step, _nearest_on_lanes(step, streets)], DOORSTEP_HALF_WIDTH)


func material() -> ShaderMaterial:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = SHADER
	painted.set_shader_parameter(&"grass", GRASS)
	painted.set_shader_parameter(&"cobbles", COBBLES)
	painted.set_shader_parameter(&"lanes", PackedVector4Array(lanes))
	painted.set_shader_parameter(&"lane_half_widths", half_widths)
	painted.set_shader_parameter(&"lane_ways", ways)
	painted.set_shader_parameter(&"lane_count", lanes.size())
	painted.set_shader_parameter(&"square", PackedVector3Array(VillagePlan.SQUARE))
	painted.set_shader_parameter(&"rounded_corners", VillagePlan.ROUNDED_CORNERS)
	painted.set_shader_parameter(&"river", Vector4(VillagePlan.RIVER_X, VillagePlan.RIVER_HALF_WIDTH, VillagePlan.RIVER_REACH.x, VillagePlan.RIVER_REACH.y))
	painted.set_shader_parameter(&"meander", Vector4(VillagePlan.RIVER_SWING, VillagePlan.RIVER_BEND, VillagePlan.BRIDGE_CALM, VillagePlan.RIVER_WIDENING))
	painted.set_shader_parameter(&"pond", _centre_and_half(VillagePlan.POND))
	return painted


func distance_to_paving(spot: Vector2) -> float:
	var nearest: float = _distance_to_square(spot)
	var this_way: float = INF
	for i: int in lanes.size():
		this_way = minf(this_way, spot.distance_to(_nearest_on_lane(spot, lanes[i])) - half_widths[i])
		if i + 1 == lanes.size() or ways[i + 1] != ways[i]:
			nearest = VillagePlan.smooth_union(nearest, this_way)
			this_way = INF
	return nearest


func is_water(spot: Vector2) -> bool:
	return VillagePlan.distance_to_water(spot) < 0.0 and distance_to_paving(spot) > 0.0


func _add_way(line: PackedVector2Array, half_width: float) -> void:
	var way: int = ways[-1] + 1 if not ways.is_empty() else 0
	for i: int in line.size() - 1:
		lanes.append(Vector4(line[i].x, line[i].y, line[i + 1].x, line[i + 1].y))
		half_widths.append(half_width)
		ways.append(way)


static func _distance_to_square(spot: Vector2) -> float:
	var nearest: float = INF
	for paved: Vector3 in VillagePlan.SQUARE:
		var edge: float = spot.distance_to(Vector2(paved.x, paved.y)) - paved.z
		nearest = edge if nearest == INF else VillagePlan.smooth_union(nearest, edge)
	return nearest


static func _nearest_on_lanes(spot: Vector2, among: Array[Vector4]) -> Vector2:
	var nearest: Vector2 = VillagePlan.SQUARE_CENTRE
	for lane: Vector4 in among:
		var candidate: Vector2 = _nearest_on_lane(spot, lane)
		if spot.distance_to(candidate) < spot.distance_to(nearest):
			nearest = candidate
	return nearest


static func _nearest_on_lane(spot: Vector2, lane: Vector4) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(spot, Vector2(lane.x, lane.y), Vector2(lane.z, lane.w))


static func _centre_and_half(area: Rect2) -> Vector4:
	var centre: Vector2 = area.get_center()
	return Vector4(centre.x, centre.y, area.size.x * 0.5, area.size.y * 0.5)
