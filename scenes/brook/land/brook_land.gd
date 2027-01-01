class_name BrookLand
extends Node3D

const GRASS_COUNT: int = 2600
const FARAWAY_COUNT: int = 46
const SEED: int = 1874

var ground: MovingGround
var grass: PaintedGroup
var board: CarvedBoard


static func around(moving: MovingGround) -> BrookLand:
	var land: BrookLand = BrookLand.new()
	land.name = "Land"
	land.ground = moving
	return land


func _ready() -> void:
	_lay_the_hills()
	add_child(Enclosure.around(VillagePlan.walls(BrookPlan.map["walls"]), BrookPlan.height_at, BrookPlan.distance_to_brook, 0.1))
	_sink_the_board()
	_plant_the_spade()
	_plant()


func cut_the_grass(spot: Vector2, reach: float) -> void:
	for i: int in grass.spots.size():
		if Vector2(grass.spots[i].x, grass.spots[i].z).distance_to(spot) < reach:
			grass.grow_to(i, 0.0)


func _lay_the_hills() -> void:
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = VillageGround.SHADER
	painted.set_shader_parameter(&"grass", VillageGround.GRASS)
	painted.set_shader_parameter(&"cobbles", preload("res://assets/art/faces/ground_path_v1.png"))
	painted.set_shader_parameter(&"lanes", PackedVector4Array([Vector4(0.8, 15.5, 1.2, 40.0)]))
	painted.set_shader_parameter(&"lane_half_widths", PackedFloat32Array([0.9]))
	painted.set_shader_parameter(&"lane_ways", PackedInt32Array([0]))
	painted.set_shader_parameter(&"lane_count", 1)
	var far: Vector3 = Vector3(0.8, 44.0, 0.1)
	painted.set_shader_parameter(&"square", PackedVector3Array([far, far, far, far, far]))
	painted.set_shader_parameter(&"water_deep", MillGround.MUD)
	painted.set_shader_parameter(&"bank", MillGround.PEBBLES)
	var hills: MeshInstance3D = MeshInstance3D.new()
	hills.name = "Hills"
	hills.mesh = ReliefMesh.new(BrookPlan.outside_height_at, BrookPlan.distance_to_brook, BrookPlan.ground().grow(3.0)).mesh
	hills.material_override = painted
	add_child(hills)


func _sink_the_board() -> void:
	var spot: Vector2 = BrookPlan.spot("board")
	board = CarvedBoard.saying(BrookPlan.map["board_words"], Vector3(1.9, 0.62, 0.07), 0.15)
	board.transform = Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.95), Vector3(spot.x, ground.height_at(spot) + 0.17, spot.y))
	add_child(board)


func _plant_the_spade() -> void:
	var spade: MeshInstance3D = Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3(0.0, 0.2, 0.0), Vector3(0.0, 1.05, 0.0), 0.022).pole(Vector3(-0.1, 1.06, 0.0), Vector3(0.1, 1.06, 0.0), 0.022).built("Spade")
	spade.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).board(Vector3(0.2, 0.34, 0.02), Vector3(0.0, 0.07, 0.0)).built("Blade"))
	var spot: Vector2 = BrookPlan.spot("spade")
	spade.transform = Transform3D(Basis.from_euler(Vector3(0.16, 0.5, 0.1)), Vector3(spot.x, ground.height_at(spot), spot.y))
	add_child(spade)


func _plant() -> void:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = SEED
	for kind: String in BrookPlan.map["trees"]:
		_plant_trees(kind, VillagePlan.points(BrookPlan.map["trees"][kind]), 1.0, chance)
	for kind: String in ["Lindens", "Poplars"]:
		var far: PackedVector2Array = PackedVector2Array()
		while far.size() < FARAWAY_COUNT / 2:
			var spot: Vector2 = Vector2.from_angle(chance.randf() * TAU) * chance.randf_range(25.0, 80.0)
			if BrookPlan.distance_to_brook(spot) > 3.0:
				far.append(spot)
		_plant_trees(kind, far, 1.15, chance)
	grass = GrassTuft.meadow(_wild_spots(chance), chance)
	add_child(grass)


func _plant_trees(kind: String, where: PackedVector2Array, taller: float, chance: RandomNumberGenerator) -> void:
	var planting: Dictionary = VillageGarden.TREES[kind]
	var stands: Array[Vector3] = []
	for spot: Vector2 in where:
		stands.append(Vector3(spot.x, BrookPlan.height_at(spot) if BrookPlan.ground().has_point(spot) else BrookPlan.outside_height_at(spot), spot.y))
	var group: PaintedGroup = PaintedGroup.leafy(planting["species"], planting["height"] * taller, stands, planting["wind"], chance)
	add_child(group)
	group.stop_the_postman(Solids.post(planting["trunk"]))
	if kind != "Willows":
		group.hide_what_is_behind(planting["crown"], planting["height"] * planting["branches_from"], planting["height"])


func _wild_spots(chance: RandomNumberGenerator) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	while spots.size() < GRASS_COUNT:
		var spot: Vector2 = Vector2(chance.randf_range(-13.0, 13.0), chance.randf_range(-14.4, 14.4))
		if minf(BrookPlan.distance_to_water(spot), BrookPlan.distance_to_old_bed(spot)) > 0.35:
			spots.append(Vector3(spot.x, ground.height_at(spot), spot.y))
	return spots
