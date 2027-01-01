class_name BrookPiece
extends Node3D

const FALLS: float = 7.0
const SHINE: Color = Color(1.0, 0.95, 0.78, 0.3)

var spot: Vector2
var base: float = 0.0
var turned: float = 0.0
var is_held: bool = false
var tall: float
var thick: float
var half_long: float = 0.0
var sits: float

static var _shine: StandardMaterial3D


func _process(delta: float) -> void:
	if not is_held:
		transform = transform.interpolate_with(rest(), 1.0 - exp(-FALLS * delta))


func rest() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turned), Vector3(spot.x, base + sits, spot.y))


func gap_to(where: Vector2) -> float:
	var along: Vector2 = Vector2(cos(turned), -sin(turned)) * half_long
	return where.distance_to(Geometry2D.get_closest_point_to_segment(where, spot - along, spot + along))


func covers(where: Vector2) -> bool:
	return gap_to(where) < thick


func shine(is_chosen: bool) -> void:
	shine_on(self, is_chosen)


static func shine_on(thing: Node3D, is_chosen: bool) -> void:
	if _shine == null:
		_shine = StandardMaterial3D.new()
		_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shine.albedo_color = SHINE
	for body: Node in thing.find_children("*", "MeshInstance3D", true, false):
		(body as MeshInstance3D).material_overlay = _shine if is_chosen else null
