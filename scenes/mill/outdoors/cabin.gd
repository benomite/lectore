class_name Cabin
extends Node3D

const SIZE: Vector3 = Vector3(2.0, 1.75, 1.9)
const FLOOR: float = 0.16
const PLANKS: int = 9
const LEANS: float = 0.07
const SIDES: Dictionary = {&"back": Vector3.FORWARD, &"front": Vector3.BACK, &"left": Vector3.LEFT, &"right": Vector3.RIGHT}

var guest: Node3D

var _roof: Node3D
var _walls: Dictionary = {}
var _body: StaticBody3D


func _ready() -> void:
	rotation.z = LEANS
	var planks: Dictionary = {}
	for side: StringName in SIDES:
		planks[side] = Joinery.of(Joinery.WOOD, Joinery.OAK)
	var floor_boards: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 6
	for i: int in PLANKS:
		var along: float = (float(i) + 0.5) / PLANKS - 0.5
		var tall: float = SIZE.y + chance.randf_range(-0.1, 0.05)
		planks[&"back"].board(Vector3(SIZE.x / PLANKS * 0.95, tall, 0.05), Vector3(along * SIZE.x, tall * 0.5, -SIZE.z * 0.5), Vector3(0.0, 0.0, chance.randf_range(-0.03, 0.03)))
		for side: float in [-0.5, 0.5]:
			if i != 5 or side < 0.0:
				planks[&"left" if side < 0.0 else &"right"].board(Vector3(0.05, tall, SIZE.z / PLANKS * 0.95), Vector3(side * SIZE.x, tall * 0.5, along * SIZE.z), Vector3(chance.randf_range(-0.03, 0.03), 0.0, 0.0))
		floor_boards.board(Vector3(SIZE.x, 0.05, SIZE.z / PLANKS * 0.96), Vector3(0.0, FLOOR, along * SIZE.z))
		if absf(along) > 0.24:
			planks[&"front"].board(Vector3(SIZE.x / PLANKS * 0.95, tall, 0.05), Vector3(along * SIZE.x, tall * 0.5, SIZE.z * 0.5))
	add_child(floor_boards.built("Floor"))
	for side: StringName in SIDES:
		_walls[side] = planks[side].built("Wall_%s" % side)
		add_child(_walls[side])
	var roof: Joinery = Joinery.of(Joinery.SHINGLES, Color(0.95, 0.86, 0.82), 1.2)
	for side: float in [-1.0, 1.0]:
		roof.board(Vector3(1.35, 0.07, SIZE.z + 0.5), Vector3(side * 0.55, SIZE.y + 0.3, 0.0), Vector3(0.0, 0.0, -side * 0.58))
	_roof = roof.built("Roof")
	add_child(_roof)
	add_child(Joinery.of(Joinery.PLASTER, Color(0.8, 0.45, 0.4)).board(Vector3(1.0, 0.09, 0.62), Vector3(-0.35, FLOOR + 0.07, -0.45)).built("Blanket"))
	_body = Solids.walls(self, [_wall(Vector3(SIZE.x, 2.0, 0.12), Vector3(0.0, 1.0, -SIZE.z * 0.5)),
		_wall(Vector3(0.12, 2.0, SIZE.z), Vector3(-SIZE.x * 0.5, 1.0, 0.0)), _wall(Vector3(0.12, 2.0, SIZE.z), Vector3(SIZE.x * 0.5, 1.0, 0.0)),
		_wall(Vector3(SIZE.x + 0.4, 0.9, SIZE.z + 0.5), Vector3(0.0, SIZE.y + 0.45, 0.0))])


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var is_visited: bool = camera != null and guest != null and shelters(guest.global_position)
	_roof.visible = not is_visited
	_body.collision_layer = Solids.FURNITURE if is_visited else Solids.WALLS
	for side: StringName in SIDES:
		_walls[side].visible = not is_visited or to_local(camera.global_position).dot(SIDES[side]) < absf(SIZE.dot(SIDES[side])) * 0.5


func shelters(spot: Vector3) -> bool:
	var inside: Vector3 = to_local(spot)
	return absf(inside.x) < SIZE.x * 0.5 and absf(inside.z) < SIZE.z * 0.5


static func _wall(size: Vector3, at: Vector3) -> CollisionShape3D:
	var wall: CollisionShape3D = Solids.box(size)
	wall.position = at
	return wall
