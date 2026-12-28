class_name VillageGround
extends RefCounted

const SHADER: Shader = preload("res://shaders/village_ground.gdshader")
const GRASS: Texture2D = preload("res://assets/art/faces/ground_grass_v1.png")
const COBBLES: Texture2D = preload("res://assets/art/faces/ground_cobbles_v1.png")

const SQUARE: Rect2 = Rect2(-11.0, -9.0, 22.0, 16.5)
const SQUARE_ROUNDNESS: float = 3.0
const DOORSTEP_HALF_WIDTH: float = 0.8
const RIVER_X: float = 38.0
const RIVER_HALF_WIDTH: float = 1.6
const RIVER_REACH: Vector2 = Vector2(-40.0, 60.0)
const POND: Rect2 = Rect2(-7.0, 30.5, 14.0, 6.5)

var lanes: Array[Vector4] = []
var half_widths: PackedFloat32Array = PackedFloat32Array()


func _init(streets: Array[Dictionary], street_width: float, doors: Array[Vector3]) -> void:
	for street: Dictionary in streets:
		_add_lane(street["from"], street["to"], street_width * 0.5)
	var street_lanes: Array[Vector4] = lanes.duplicate()
	for door: Vector3 in doors:
		var step: Vector2 = Vector2(door.x, door.z)
		_add_lane(step, _nearest_on_lanes(step, street_lanes), DOORSTEP_HALF_WIDTH)


func material() -> ShaderMaterial:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = SHADER
	painted.set_shader_parameter(&"grass", GRASS)
	painted.set_shader_parameter(&"cobbles", COBBLES)
	painted.set_shader_parameter(&"lanes", PackedVector4Array(lanes))
	painted.set_shader_parameter(&"lane_half_widths", half_widths)
	painted.set_shader_parameter(&"lane_count", lanes.size())
	painted.set_shader_parameter(&"square", _centre_and_half(SQUARE))
	painted.set_shader_parameter(&"square_roundness", SQUARE_ROUNDNESS)
	painted.set_shader_parameter(&"river", Vector4(RIVER_X, RIVER_HALF_WIDTH, RIVER_REACH.x, RIVER_REACH.y))
	painted.set_shader_parameter(&"pond", _centre_and_half(POND))
	return painted


func distance_to_paving(spot: Vector2) -> float:
	var nearest: float = _distance_to_square(spot)
	for i: int in lanes.size():
		nearest = minf(nearest, spot.distance_to(_nearest_on_lane(spot, lanes[i])) - half_widths[i])
	return nearest


static func distance_to_water(spot: Vector2) -> float:
	var half: Vector2 = POND.size * 0.5
	var to_pond: float = (((spot - POND.get_center()) / half).length() - 1.0) * minf(half.x, half.y)
	return minf(absf(spot.x - RIVER_X) - RIVER_HALF_WIDTH, to_pond)


func _add_lane(from: Vector2, to: Vector2, half_width: float) -> void:
	lanes.append(Vector4(from.x, from.y, to.x, to.y))
	half_widths.append(half_width)


static func _distance_to_square(spot: Vector2) -> float:
	var past: Vector2 = (spot - SQUARE.get_center()).abs() - SQUARE.size * 0.5 + Vector2.ONE * SQUARE_ROUNDNESS
	return past.max(Vector2.ZERO).length() + minf(maxf(past.x, past.y), 0.0) - SQUARE_ROUNDNESS


static func _nearest_on_lanes(spot: Vector2, among: Array[Vector4]) -> Vector2:
	var nearest: Vector2 = SQUARE.get_center()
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
