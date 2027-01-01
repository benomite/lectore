class_name YardLand
extends Node3D

const GRASS_COUNT: int = 2600
const POPPIES_COUNT: int = 110
const CLEAR_OF_THE_WORK: float = 5.2
const SEED: int = 1874
const POND_STONES: int = 17
const POND_STONE: float = 0.36


func _ready() -> void:
	_lay_the_ground()
	_pour("Brook", Rect2(YardPlan.map["brook"]["middle"] - 2.0, -70.0, 4.0, 140.0), YardPlan.map["brook"]["level"], Vector2(0.0, 0.5))
	var pond: Array = YardPlan.map["pond"]
	_pour("Pond", Rect2(pond[0], pond[1], 0.0, 0.0).grow(pond[2] + 0.35), YardPlan.POND_LEVEL, VillageWater.STILL)
	var wall: Array[PackedVector2Array] = [YardPlan.points(YardPlan.map["wall"])]
	add_child(Enclosure.around(wall, YardPlan.height_at, YardPlan.distance_to_brook, YardPlan.map["brook"]["level"]))
	_ring_the_pond_with_stones()
	_plant()


func keep_the_ink_above(ink: ShaderMaterial) -> void:
	var brook: Dictionary = YardPlan.map["brook"]
	var pond: Array = YardPlan.map["pond"]
	ink.set_shader_parameter(&"water_bounds", PackedVector4Array([
		VillageWater.corners(Rect2(brook["middle"] - brook["half_width"], -70.0, brook["half_width"] * 2.0, 140.0)), VillageWater.corners(Rect2(pond[0], pond[1], 0.0, 0.0).grow(pond[2]))]))
	ink.set_shader_parameter(&"water_levels", PackedFloat32Array([brook["level"], YardPlan.POND_LEVEL]))


func _lay_the_ground() -> void:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = VillageGround.SHADER
	painted.set_shader_parameter(&"grass", VillageGround.GRASS)
	painted.set_shader_parameter(&"cobbles", preload("res://assets/art/faces/ground_path_v1.png"))
	painted.set_shader_parameter(&"lanes", PackedVector4Array([Vector4(0.0, 14.5, 0.6, 5.5)]))
	painted.set_shader_parameter(&"lane_half_widths", PackedFloat32Array([0.9]))
	painted.set_shader_parameter(&"lane_ways", PackedInt32Array([0]))
	painted.set_shader_parameter(&"lane_count", 1)
	painted.set_shader_parameter(&"square", PackedVector3Array([Vector3(-0.5, 4.0, 2.6), Vector3(1.8, 3.6, 2.4), Vector3(-1.6, 3.8, 2.0), Vector3(0.4, 5.0, 1.8), Vector3(0.0, 4.0, 2.0)]))
	painted.set_shader_parameter(&"water_deep", MillGround.MUD)
	painted.set_shader_parameter(&"bank", MillGround.PEBBLES)
	var land: MeshInstance3D = MeshInstance3D.new()
	land.name = "Ground"
	land.mesh = YardPlan.relief().mesh
	land.material_override = painted
	add_child(land)


func _pour(water_name: String, area: Rect2, level: float, current: Vector2) -> void:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = VillageWater.SHADER
	painted.set_shader_parameter(&"wake_seconds", VillageWater.WAKE_SECONDS)
	painted.set_shader_parameter(&"metres_per_uv", area.size)
	painted.set_shader_parameter(&"current", current)
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = area.size
	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = water_name
	water.mesh = sheet
	water.material_override = painted
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(area.get_center().x, level, area.get_center().y)
	add_child(water)


func _ring_the_pond_with_stones() -> void:
	var pond: Array = YardPlan.map["pond"]
	for i: int in POND_STONES:
		var stone: MeshInstance3D = SteppingStones.boulder(i)
		var where: Vector2 = Vector2(pond[0], pond[1]) + Vector2.from_angle(TAU * i / POND_STONES) * (pond[2] + 0.06)
		stone.transform = Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * POND_STONE * (0.85 + 0.3 * fposmod(i * 0.618, 1.0))), Vector3(where.x, -0.04, where.y))
		add_child(stone)


func _plant() -> void:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = SEED
	for kind: String in YardPlan.map["trees"]:
		var planting: Dictionary = VillageGarden.TREES[kind]
		var stands: Array[Vector3] = []
		for where: Vector2 in YardPlan.points(YardPlan.map["trees"][kind]):
			stands.append(YardPlan.on_ground(where))
		var group: PaintedGroup = PaintedGroup.leafy(planting["species"], planting["height"], stands, planting["wind"], chance)
		group.name = kind
		add_child(group)
		group.stop_the_postman(Solids.post(planting["trunk"]))
		group.hide_what_is_behind(planting["crown"], planting["height"] * planting["branches_from"], planting["height"])
	add_child(GrassTuft.meadow(_wild_spots(GRASS_COUNT, chance), chance))
	add_child(PaintedGroup.tufts(VillageGarden.POPPIES, 0.5, _wild_spots(POPPIES_COUNT, chance), 0.07, chance))


func _wild_spots(count: int, chance: RandomNumberGenerator) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	while spots.size() < count:
		var where: Vector2 = Vector2(chance.randf_range(-20.0, 18.0), chance.randf_range(-18.0, 17.0))
		if YardPlan.distance_to_water(where) > 0.2 and where.distance_to(Vector2(-0.5, 1.5)) > CLEAR_OF_THE_WORK:
			spots.append(YardPlan.on_ground(where))
	return spots
