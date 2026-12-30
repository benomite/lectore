class_name MillWaters
extends Node3D

const CELL: float = 0.5
const UNDER_THE_BANK: float = 0.95
const RIVER_MARGIN: float = 1.0
const SINKS_WHEN_DRY: float = 1.0
const HEADRACE_WATER: float = 1.3
const SMALLEST_FLOW: float = 0.02
const FOAM_EVERY: float = 0.16
const STILL: Vector2 = Vector2(0.04, 0.02)
const FALL_SPEED: Vector2 = Vector2(0.0, 1.7)

var works: MillWorks

var _wakes: Array[Vector4] = []
var _next_wake: int = 0
var _next_foam: float = 0.0
var _surfaces: Array[MeshInstance3D] = []
var _pond: MeshInstance3D
var _spillway: MeshInstance3D
var _headrace: MeshInstance3D
var _over_the_wheel: MeshInstance3D
var _out_of_the_gate: MeshInstance3D
var _ink: ShaderMaterial


func _init(mill_works: MillWorks, ink: ShaderMaterial) -> void:
	works = mill_works
	_ink = ink


func _ready() -> void:
	for i: int in VillageWater.MOST_WAKES:
		_wakes.append(Vector4(0.0, 0.0, VillageWater.WAKE_SECONDS, 0.0))
	_show("River", MillPlan.river.ribbon(RIVER_MARGIN), Vector2(0.0, 0.36)).position.y = MillRelief.RIVER_LEVEL
	_show("Tailrace", _strip(MillPlan.tailrace, MillPlan.TAILRACE_HALF_WIDTH + 0.6), Vector2(0.0, 0.5)).position.y = MillRelief.RIVER_LEVEL - 0.01
	_pond = _show("Pond", _sheet(MillPlan.pond_bounds().grow(1.0), MillPlan.distance_to_pond, func(_spot: Vector2) -> float: return 0.0), STILL)
	var flooded: Rect2 = Rect2(MillPlan.hollow.x, MillPlan.hollow.y, 0.0, 0.0).grow(MillPlan.hollow.z + 7.0)
	_spillway = _show("Spillway", _sheet(flooded, _distance_to_the_overflow, MillRelief.spillway_level_at), Vector2(0.0, 0.3))
	_headrace = _show("Headrace", _strip(PackedVector2Array([MillPlan.headrace[0] + Vector2.UP * 0.4, MillPlan.headrace[1] + Vector2.UP * 0.1]), 0.55), Vector2(0.0, 0.8))
	_headrace.position.y = HEADRACE_WATER
	_over_the_wheel = _show("OverTheWheel", _fall(0.95, 1.5, 0.45), FALL_SPEED)
	_over_the_wheel.position = Vector3(MillPlan.headrace[1].x, HEADRACE_WATER, MillPlan.headrace[1].y - 0.12)
	_out_of_the_gate = _show("OutOfTheGate", _fall(1.3, 0.75, 0.7), FALL_SPEED)
	var gate: Vector2 = MillPlan.spot("small_gate")
	_out_of_the_gate.position = Vector3(gate.x, 0.7, gate.y + 0.5)
	flow(0.0)


func _process(delta: float) -> void:
	flow(delta)


func flow(seconds: float) -> void:
	_pond.position.y = works.pond_level
	_spillway.position.y = -(1.0 - works.flood) * SINKS_WHEN_DRY
	_spillway.visible = works.flood > SMALLEST_FLOW
	_headrace.visible = works.water_on_the_wheel() > SMALLEST_FLOW
	_headrace.position.y = HEADRACE_WATER - (1.0 - works.water_on_the_wheel()) * 0.3
	_over_the_wheel.visible = works.water_on_the_wheel() > 0.5
	_out_of_the_gate.visible = works.small_gate > 0.3
	for i: int in _wakes.size():
		_wakes[i].z = minf(_wakes[i].z + seconds, VillageWater.WAKE_SECONDS)
	_foam_where_it_falls(seconds)
	for surface: MeshInstance3D in _surfaces:
		(surface.material_override as ShaderMaterial).set_shader_parameter(&"wakes", PackedVector4Array(_wakes))
	_keep_the_ink_above()


func ripple_from(spot: Vector3, size: float = 0.25) -> void:
	_wakes[_next_wake] = Vector4(spot.x, spot.z, 0.0, size)
	_next_wake = (_next_wake + 1) % _wakes.size()


func depth_at(spot: Vector2) -> float:
	return maxf(level_at(spot) - MillRelief.walk_height_at(spot), 0.0)


func level_at(spot: Vector2) -> float:
	if MillPlan.distance_to_pond(spot) < UNDER_THE_BANK:
		return works.pond_level
	if _distance_to_the_overflow(spot) < 0.0 and works.flood > SMALLEST_FLOW:
		return maxf(MillRelief.spillway_level_at(spot) - (1.0 - works.flood) * SINKS_WHEN_DRY, _river_level_at(spot))
	return _river_level_at(spot)


static func _river_level_at(spot: Vector2) -> float:
	return MillRelief.RIVER_LEVEL if MillPlan.distance_to_river(spot) < RIVER_MARGIN else -INF


static func _distance_to_the_overflow(spot: Vector2) -> float:
	return maxf(MillPlan.distance_to_spillway(spot) - 0.5, 1.4 - MillPlan.distance_to_pond(spot))


func _foam_where_it_falls(seconds: float) -> void:
	_next_foam -= seconds
	if _next_foam > 0.0:
		return
	_next_foam = FOAM_EVERY
	if works.water_on_the_wheel() > 0.5:
		var wheel: Vector2 = MillPlan.spot("wheel")
		ripple_from(Vector3(wheel.x + randf_range(-0.5, 0.5), 0.0, wheel.y + randf_range(-1.0, 0.8)), 0.05)
	elif works.small_gate > 0.5:
		var gate: Vector2 = MillPlan.spot("small_gate")
		ripple_from(Vector3(gate.x + randf_range(-0.5, 0.5), 0.0, gate.y + 1.3), 0.05)


func _keep_the_ink_above() -> void:
	var overflow: Rect2 = Rect2(MillPlan.hollow.x, MillPlan.hollow.y, 0.0, 0.0).grow(MillPlan.hollow.z + 1.0)
	_ink.set_shader_parameter(&"water_bounds", PackedVector4Array([
		VillageWater.corners(MillPlan.river.bounds(RIVER_MARGIN)), VillageWater.corners(MillPlan.pond_bounds()), VillageWater.corners(overflow)]))
	_ink.set_shader_parameter(&"water_levels", PackedFloat32Array([
		MillRelief.RIVER_LEVEL, works.pond_level, _spillway.position.y + MillRelief.SPILLWAY_TOP * 0.4 if _spillway.visible else MillRelief.RIVER_LEVEL]))


func _show(surface_name: String, sheet: Mesh, current: Vector2) -> MeshInstance3D:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = VillageWater.SHADER
	painted.set_shader_parameter(&"wake_seconds", VillageWater.WAKE_SECONDS)
	painted.set_shader_parameter(&"current", current)
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = surface_name
	surface.mesh = sheet
	surface.material_override = painted
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	_surfaces.append(surface)
	return surface


static func _sheet(area: Rect2, distance: Callable, level: Callable) -> ArrayMesh:
	var brush: SurfaceTool = _new_brush()
	for row: int in ceili(area.size.y / CELL):
		for column: int in ceili(area.size.x / CELL):
			var corner: Vector2 = area.position + Vector2(column, row) * CELL
			if distance.call(corner + Vector2.ONE * CELL * 0.5) < UNDER_THE_BANK:
				for step: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var spot: Vector2 = corner + step * CELL
					brush.set_uv(spot)
					brush.add_vertex(Vector3(spot.x, level.call(spot), spot.y))
	return brush.commit()


static func _strip(line: PackedVector2Array, half_width: float) -> ArrayMesh:
	var brush: SurfaceTool = _new_brush()
	var travelled: float = 0.0
	for i: int in line.size() - 1:
		var length: float = line[i].distance_to(line[i + 1])
		for step: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			var side: Vector2 = _across(line, i + int(step.y)) * step.x * half_width
			var spot: Vector2 = line[i + int(step.y)] + side
			brush.set_uv(Vector2(step.x * half_width, travelled + step.y * length))
			brush.add_vertex(Vector3(spot.x, 0.0, spot.y))
		travelled += length
	return brush.commit()


static func _across(line: PackedVector2Array, at: int) -> Vector2:
	return (line[mini(at + 1, line.size() - 1)] - line[maxi(at - 1, 0)]).normalized().orthogonal()


static func _fall(width: float, height: float, reach: float) -> ArrayMesh:
	var brush: SurfaceTool = _new_brush()
	var steps: int = 6
	for i: int in steps:
		for step: Vector2 in [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(-0.5, 0), Vector2(0.5, 1), Vector2(-0.5, 1)]:
			var share: float = (i + step.y) / steps
			brush.set_uv(Vector2(step.x * width * 3.0, share * height))
			brush.add_vertex(Vector3(step.x * width, -height * share * share, reach * share))
	return brush.commit()


static func _new_brush() -> SurfaceTool:
	var brush: SurfaceTool = SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	brush.set_normal(Vector3.UP)
	return brush
