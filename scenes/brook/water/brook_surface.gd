class_name BrookSurface
extends Node3D

const WATER: Shader = preload("res://shaders/living_water.gdshader")
const GROUND: Shader = preload("res://shaders/living_ground.gdshader")
const MOST_WAKES: int = 16
const SOAKS: float = 0.12
const DRIES: float = 0.012
const HIDDEN_UNDER: float = 0.25

var ground: MovingGround

var _flow_before: ImageTexture
var _flow_now: ImageTexture
var _earth: ImageTexture
var _water_paint: ShaderMaterial = ShaderMaterial.new()
var _ground_paint: ShaderMaterial = ShaderMaterial.new()
var _wet: PackedFloat32Array = PackedFloat32Array()
var _since_the_step: float = 0.0
var _is_to_be_painted: bool = false
var _wakes: Array[Vector4] = []
var _next_wake: int = 0


static func of(moving: MovingGround) -> BrookSurface:
	var surface: BrookSurface = BrookSurface.new()
	surface.name = "BrookSurface"
	surface.ground = moving
	return surface


func _ready() -> void:
	_wet.resize(ground.bare.size())
	for index: int in _wet.size():
		_wet[index] = 1.0 if ground.water.depth[index] > FlowingWater.FILM else 0.0
	for i: int in MOST_WAKES:
		_wakes.append(Vector4(0.0, 0.0, VillageWater.WAKE_SECONDS, 0.0))
	_flow_now = ImageTexture.create_from_image(_picture_of_the_flow())
	_flow_before = ImageTexture.create_from_image(_flow_now.get_image())
	_earth = ImageTexture.create_from_image(_picture_of_the_earth())
	_ground_paint.shader = GROUND
	_ground_paint.set_shader_parameter(&"grass", VillageGround.GRASS)
	_ground_paint.set_shader_parameter(&"metres", BrookPlan.ground().size)
	_ground_paint.set_shader_parameter(&"earth_now", _earth)
	_water_paint.shader = WATER
	_water_paint.set_shader_parameter(&"wake_seconds", VillageWater.WAKE_SECONDS)
	_water_paint.set_shader_parameter(&"flow_before", _flow_before)
	_water_paint.set_shader_parameter(&"flow_now", _flow_now)
	_sheet("Ground", _ground_paint)
	_sheet("Water", _water_paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_since_the_step += delta
	if _is_to_be_painted:
		_paint_what_changed()
	elif _since_the_step >= FlowingWater.STEP:
		ground.water.flow_once()
		_is_to_be_painted = true
	_water_paint.set_shader_parameter(&"between", clampf(_since_the_step / FlowingWater.STEP, 0.0, 1.0))
	_let_the_wakes_fade(delta)


func point_at(spot: Vector2, reach: float, strength: float) -> void:
	_ground_paint.set_shader_parameter(&"aimed_at", Vector3(spot.x, spot.y, reach))
	_ground_paint.set_shader_parameter(&"aim_strength", strength)


func ripple_from(spot: Vector3, size: float = 0.25) -> void:
	_wakes[_next_wake] = Vector4(spot.x, spot.z, 0.0, size)
	_next_wake = (_next_wake + 1) % MOST_WAKES


func _paint_what_changed() -> void:
	_is_to_be_painted = false
	_since_the_step = fmod(_since_the_step, FlowingWater.STEP)
	_flow_before.update(_flow_now.get_image())
	_flow_now.update(_picture_of_the_flow())
	_earth.update(_picture_of_the_earth())


func _let_the_wakes_fade(delta: float) -> void:
	for i: int in MOST_WAKES:
		_wakes[i].z = minf(_wakes[i].z + delta, VillageWater.WAKE_SECONDS)
	_water_paint.set_shader_parameter(&"wakes", PackedVector4Array(_wakes))


func _picture_of_the_flow() -> Image:
	var water: FlowingWater = ground.water
	var painted: PackedFloat32Array = PackedFloat32Array()
	painted.resize(water.depth.size() * 4)
	for row: int in range(1, water.rows - 1):
		for column: int in range(1, water.columns - 1):
			var index: int = row * water.columns + column
			var deep: float = water.depth[index]
			var at: int = index * 4
			if deep > FlowingWater.FILM:
				var current: Vector2 = water.current_at(index)
				painted[at] = water.bed[index] + deep
				painted[at + 1] = deep
				painted[at + 2] = current.x
				painted[at + 3] = current.y
			else:
				painted[at] = _level_beside(index)
	return _as_picture(painted)


func _level_beside(index: int) -> float:
	var water: FlowingWater = ground.water
	var sum: float = 0.0
	var wet: int = 0
	for step: int in [-1, 1, -water.columns, water.columns]:
		if water.depth[index + step] > FlowingWater.FILM:
			sum += water.bed[index + step] + water.depth[index + step]
			wet += 1
	return minf(sum / wet, water.bed[index]) if wet > 0 else water.bed[index] - HIDDEN_UNDER


func _picture_of_the_earth() -> Image:
	var water: FlowingWater = ground.water
	var painted: PackedFloat32Array = PackedFloat32Array()
	painted.resize(water.depth.size() * 4)
	for index: int in water.depth.size():
		_wet[index] = move_toward(_wet[index], 1.0, SOAKS) if water.depth[index] > FlowingWater.FILM else maxf(0.0, _wet[index] - DRIES * FlowingWater.STEP)
		painted[index * 4] = ground.earth_at(index)
		painted[index * 4 + 1] = ground.bare[index]
		painted[index * 4 + 2] = _wet[index]
	return _as_picture(painted)


func _as_picture(painted: PackedFloat32Array) -> Image:
	var picture: Image = Image.create_from_data(ground.water.columns, ground.water.rows, false, Image.FORMAT_RGBAF, painted.to_byte_array())
	picture.convert(Image.FORMAT_RGBAH)
	return picture


func _sheet(sheet_name: String, paint: ShaderMaterial) -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.name = sheet_name
	sheet.mesh = _grid()
	sheet.material_override = paint
	sheet.custom_aabb = AABB(Vector3(-15.0, -3.0, -16.0), Vector3(30.0, 8.0, 32.0))
	add_child(sheet)
	return sheet


func _grid() -> ArrayMesh:
	var wide: int = ground.water.columns
	var long: int = ground.water.rows
	var spots: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var corners: PackedInt32Array = PackedInt32Array()
	for row: int in long:
		for column: int in wide:
			var middle: Vector2 = BrookPlan.middle_of(column, row)
			spots.append(Vector3(middle.x, 0.0, middle.y))
			uvs.append(Vector2((column + 0.5) / wide, (row + 0.5) / long))
			normals.append(Vector3.UP)
	for row: int in range(1, long - 2):
		for column: int in range(1, wide - 2):
			var corner: int = row * wide + column
			corners.append_array([corner, corner + 1, corner + wide + 1, corner, corner + wide + 1, corner + wide])
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = spots
	surface[Mesh.ARRAY_TEX_UV] = uvs
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_INDEX] = corners
	var built: ArrayMesh = ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return built
