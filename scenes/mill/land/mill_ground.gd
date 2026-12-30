class_name MillGround
extends RefCounted

const MUD: Color = Color(0.66, 0.65, 0.46)
const PEBBLES: Color = Color(0.72, 0.64, 0.48)
const SQUARE_PARTS: int = 5

var _lanes: PackedVector4Array = PackedVector4Array()
var _half_widths: PackedFloat32Array = PackedFloat32Array()
var _ways: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	for way: int in (MillPlan.map["paths"] as Array).size():
		var path: Dictionary = MillPlan.map["paths"][way]
		var line: PackedVector2Array = VillagePlan.curved(VillagePlan.points(path["line"]), VillagePlan.CURVE_STEPS)
		for i: int in line.size() - 1:
			_lanes.append(Vector4(line[i].x, line[i].y, line[i + 1].x, line[i + 1].y))
			_half_widths.append(path["half_width"])
			_ways.append(way)


func material() -> ShaderMaterial:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = VillageGround.SHADER
	painted.set_shader_parameter(&"grass", VillageGround.GRASS)
	painted.set_shader_parameter(&"cobbles", preload("res://assets/art/faces/ground_path_v1.png"))
	painted.set_shader_parameter(&"lanes", _lanes)
	painted.set_shader_parameter(&"lane_half_widths", _half_widths)
	painted.set_shader_parameter(&"lane_ways", _ways)
	painted.set_shader_parameter(&"lane_count", _lanes.size())
	painted.set_shader_parameter(&"square", _yard())
	painted.set_shader_parameter(&"water_deep", MUD)
	painted.set_shader_parameter(&"bank", PEBBLES)
	return painted


func distance_to_path(spot: Vector2) -> float:
	var nearest: float = INF
	for paved: Vector3 in _yard():
		nearest = minf(nearest, spot.distance_to(Vector2(paved.x, paved.y)) - paved.z)
	for i: int in _lanes.size():
		var foot: Vector2 = Geometry2D.get_closest_point_to_segment(spot, Vector2(_lanes[i].x, _lanes[i].y), Vector2(_lanes[i].z, _lanes[i].w))
		nearest = minf(nearest, spot.distance_to(foot) - _half_widths[i])
	return nearest


static func _yard() -> PackedVector3Array:
	var parts: Array[Vector3] = VillagePlan.spots(MillPlan.map["yard"])
	while parts.size() < SQUARE_PARTS:
		parts.append(parts[0])
	return PackedVector3Array(parts)
