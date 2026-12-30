class_name VillageWater
extends Node3D

const SHADER: Shader = preload("res://shaders/painted_water.gdshader")
const MOST_WAKES: int = 16
const WAKE_SECONDS: float = 2.6
const STILL: Vector2 = Vector2(0.05, 0.02)
const POND_SHORE: float = 5.0
const BRUSH_ROOM: float = 1.0

var river: MeshInstance3D
var pond: MeshInstance3D

var _wakes: Array[Vector4] = []
var _next: int = 0


func _ready() -> void:
	for i: int in MOST_WAKES:
		_wakes.append(Vector4(0.0, 0.0, WAKE_SECONDS, 0.0))
	river = _surface("River", VillagePlan.river.ribbon(BRUSH_ROOM), Vector2.ONE, Vector3(0.0, VillageRelief.RIVER_LEVEL, 0.0))
	var pond_area: Rect2 = VillagePlan.pond.grow(BRUSH_ROOM)
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = pond_area.size
	pond = _surface("PondWater", sheet, pond_area.size, Vector3(pond_area.get_center().x, VillageRelief.POND_LEVEL, pond_area.get_center().y))
	(pond.material_override as ShaderMaterial).set_shader_parameter(&"current", STILL)
	_show_the_wakes()


func _process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	for i: int in MOST_WAKES:
		_wakes[i].z = minf(_wakes[i].z + seconds, WAKE_SECONDS)
	_show_the_wakes()


func ripple_from(spot: Vector3, size: float = 0.25) -> void:
	_wakes[_next] = Vector4(spot.x, spot.z, 0.0, size)
	_next = (_next + 1) % MOST_WAKES


func keep_the_ink_above(ink: ShaderMaterial) -> void:
	ink.set_shader_parameter(&"river_bounds", _corners(VillagePlan.river.bounds(BRUSH_ROOM)))
	ink.set_shader_parameter(&"pond_bounds", _corners(VillagePlan.pond.grow(POND_SHORE)))
	ink.set_shader_parameter(&"water_levels", Vector2(VillageRelief.RIVER_LEVEL, VillageRelief.POND_LEVEL))


func ripples() -> int:
	return _wakes.filter(func(wake: Vector4) -> bool: return wake.z < WAKE_SECONDS).size()


func _show_the_wakes() -> void:
	for water: MeshInstance3D in [river, pond]:
		(water.material_override as ShaderMaterial).set_shader_parameter(&"wakes", PackedVector4Array(_wakes))


static func _corners(area: Rect2) -> Vector4:
	return Vector4(area.position.x, area.position.y, area.end.x, area.end.y)


func _surface(surface_name: String, sheet: Mesh, metres_per_uv: Vector2, middle: Vector3) -> MeshInstance3D:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = SHADER
	painted.set_shader_parameter(&"wake_seconds", WAKE_SECONDS)
	painted.set_shader_parameter(&"metres_per_uv", metres_per_uv)
	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = surface_name
	water.mesh = sheet
	water.material_override = painted
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = middle
	add_child(water)
	return water
