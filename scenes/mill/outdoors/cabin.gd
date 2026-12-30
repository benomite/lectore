class_name Cabin
extends Node3D

const SIZE: Vector3 = Vector3(2.0, 1.75, 1.9)
const FLOOR: float = 0.16
const PLANKS: int = 9
const LEANS: float = 0.07


func _ready() -> void:
	rotation.z = LEANS
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 6
	for i: int in PLANKS:
		var along: float = (float(i) + 0.5) / PLANKS - 0.5
		var tall: float = SIZE.y + chance.randf_range(-0.1, 0.05)
		wood.board(Vector3(SIZE.x / PLANKS * 0.95, tall, 0.05), Vector3(along * SIZE.x, tall * 0.5, -SIZE.z * 0.5), Vector3(0.0, 0.0, chance.randf_range(-0.03, 0.03)))
		for side: float in [-0.5, 0.5]:
			if i != 5 or side < 0.0:
				wood.board(Vector3(0.05, tall, SIZE.z / PLANKS * 0.95), Vector3(side * SIZE.x, tall * 0.5, along * SIZE.z), Vector3(chance.randf_range(-0.03, 0.03), 0.0, 0.0))
		wood.board(Vector3(SIZE.x, 0.05, SIZE.z / PLANKS * 0.96), Vector3(0.0, FLOOR, along * SIZE.z))
		if absf(along) > 0.24:
			wood.board(Vector3(SIZE.x / PLANKS * 0.95, tall, 0.05), Vector3(along * SIZE.x, tall * 0.5, SIZE.z * 0.5))
	add_child(wood.built("Walls"))
	var roof: Joinery = Joinery.of(Joinery.SHINGLES, Color(0.95, 0.86, 0.82), 1.2)
	for side: float in [-1.0, 1.0]:
		roof.board(Vector3(1.35, 0.07, SIZE.z + 0.5), Vector3(side * 0.55, SIZE.y + 0.3, 0.0), Vector3(0.0, 0.0, -side * 0.58))
	add_child(roof.built("Roof"))
	add_child(Joinery.of(Joinery.PLASTER, Color(0.8, 0.45, 0.4)).board(Vector3(1.0, 0.09, 0.62), Vector3(-0.35, FLOOR + 0.07, -0.45)).built("Blanket"))
	Solids.furniture(self, [_wall(Vector3(SIZE.x, 2.0, 0.12), Vector3(0.0, 1.0, -SIZE.z * 0.5)),
		_wall(Vector3(0.12, 2.0, SIZE.z), Vector3(-SIZE.x * 0.5, 1.0, 0.0)), _wall(Vector3(0.12, 2.0, SIZE.z), Vector3(SIZE.x * 0.5, 1.0, 0.0))])


static func _wall(size: Vector3, at: Vector3) -> CollisionShape3D:
	var wall: CollisionShape3D = Solids.box(size)
	wall.position = at
	return wall
