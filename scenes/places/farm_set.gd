class_name FarmSet
extends ShapedPlaceSet

const WOOD: Color = Color("#9C7550")
const WOOD_DARK: Color = Color("#6E5238")
const BARN_RED: Color = Color("#C9705A")
const HAY: Color = Color("#E3C46A")
const HAY_DARK: Color = Color("#B8923A")
const COW_WHITE: Color = Color("#F4ECDD")
const COW_SPOT: Color = Color("#7A5A48")
const COW_MUZZLE: Color = Color("#E3A9A0")
const MILK_CAN: Color = Color("#B9BEC2")
const BARN_CENTER: Vector3 = Vector3(-5.2, 0.0, -4.4)
const BARN_SIZE: Vector3 = Vector3(4.6, 2.7, 2.8)
const HAY_BALES: Array[Vector3] = [Vector3(-7.1, 0.0, -2.0), Vector3(-6.0, 0.0, -1.9), Vector3(-6.55, 0.85, -1.95), Vector3(-3.0, 0.0, -2.1)]
const MILK_CAN_SPOTS: Array[Vector3] = [Vector3(-2.9, 0.0, -1.2), Vector3(-2.45, 0.0, -1.4)]
const HEN_SPOTS: Array[Vector3] = [Vector3(-5.6, 0.0, -0.4), Vector3(-4.7, 0.0, 0.5), Vector3(-6.4, 0.0, 0.3)]
const FENCE_FROM_X: float = -8.0
const FENCE_POSTS: int = 8
const FENCE_Z: float = 2.2


func _ready() -> void:
	super()
	_build_farm()


func _build_farm() -> void:
	_lay_meadow()
	_build_barn()
	_build_fence(FENCE_FROM_X, FENCE_POSTS, FENCE_Z)
	for i: int in HAY_BALES.size():
		_build_hay_bale("HayBale%d" % (i + 1), HAY_BALES[i])
	_build_cow(Vector3(-3.7, 0.0, 0.2), 25.0)
	for i: int in HEN_SPOTS.size():
		_build_hen("Hen%d" % (i + 1), HEN_SPOTS[i], 30.0 + 80.0 * i, HEN_WHITE if i != 1 else HEN_BROWN)
	for i: int in MILK_CAN_SPOTS.size():
		_build_milk_can("MilkCan%d" % (i + 1), MILK_CAN_SPOTS[i])
	_build_trough(Vector3(-6.2, 0.0, 1.3))


func _build_barn() -> void:
	var barn := Node3D.new()
	barn.name = "Barn"
	barn.position = BARN_CENTER
	add_child(barn)
	var front: float = BARN_SIZE.z * 0.5
	_add_painted(barn, "Walls", _box(BARN_SIZE), Vector3(0, BARN_SIZE.y * 0.5, 0), PaintedFace.WALL, BARN_RED, PLANKS)
	var roof: MeshInstance3D = _add_painted(barn, "Roof", _prism(Vector3(BARN_SIZE.z + 0.9, 1.6, BARN_SIZE.x + 0.8)), Vector3(0, BARN_SIZE.y + 0.8, 0), PaintedFace.ROOF, WOOD_DARK)
	roof.rotation_degrees = Vector3(0, 90, 0)
	_add_painted(barn, "DoorFrame", _box(Vector3(2.0, 2.2, 0.1)), Vector3(0, 1.1, front + 0.03), PaintedFace.WALL, Palette.PAPER, PLANKS)
	_add_painted(barn, "DoorLeft", _box(Vector3(0.88, 2.05, 0.1)), Vector3(-0.47, 1.03, front + 0.08), PaintedFace.WALL, WOOD_DARK, PLANKS)
	_add_painted(barn, "DoorRight", _box(Vector3(0.88, 2.05, 0.1)), Vector3(0.47, 1.03, front + 0.08), PaintedFace.WALL, WOOD_DARK, PLANKS)
	for side: int in 2:
		var x: float = -0.47 if side == 0 else 0.47
		_add_painted(barn, "DoorBraceA%d" % side, _box(Vector3(1.05, 0.1, 0.06)), Vector3(x, 1.03, front + 0.15), PaintedFace.WALL, WOOD, PLANKS, Vector3(0, 0, 55))
		_add_painted(barn, "DoorBraceB%d" % side, _box(Vector3(1.05, 0.1, 0.06)), Vector3(x, 1.03, front + 0.15), PaintedFace.WALL, WOOD, PLANKS, Vector3(0, 0, -55))
	_add_painted(barn, "LoftHatch", _box(Vector3(0.9, 0.7, 0.08)), Vector3(0, 2.3, front + 0.06), PaintedFace.WALL, WOOD_DARK, PLANKS)
	_add_painted(barn, "LoftHay", _box(Vector3(0.8, 0.2, 0.1)), Vector3(0, 2.05, front + 0.1), PaintedFace.FOLIAGE, HAY)
	_add_painted(barn, "CornerLeft", _box(Vector3(0.18, BARN_SIZE.y, 0.18)), Vector3(-BARN_SIZE.x * 0.5, BARN_SIZE.y * 0.5, front), PaintedFace.WALL, Palette.PAPER, PLANKS)
	_add_painted(barn, "CornerRight", _box(Vector3(0.18, BARN_SIZE.y, 0.18)), Vector3(BARN_SIZE.x * 0.5, BARN_SIZE.y * 0.5, front), PaintedFace.WALL, Palette.PAPER, PLANKS)


func _build_hay_bale(bale_name: String, at: Vector3) -> void:
	var bale := Node3D.new()
	bale.name = bale_name
	bale.position = at
	add_child(bale)
	_add_painted(bale, "Body", _box(Vector3(1.1, 0.85, 0.8)), Vector3(0, 0.425, 0), PaintedFace.FOLIAGE, HAY)
	_add_painted(bale, "BandFront", _box(Vector3(0.08, 0.87, 0.82)), Vector3(-0.28, 0.435, 0), PaintedFace.WALL, HAY_DARK)
	_add_painted(bale, "BandBack", _box(Vector3(0.08, 0.87, 0.82)), Vector3(0.28, 0.435, 0), PaintedFace.WALL, HAY_DARK)


func _build_cow(at: Vector3, yaw_degrees: float) -> void:
	var cow := Node3D.new()
	cow.name = "Cow"
	cow.position = at
	cow.rotation_degrees = Vector3(0, yaw_degrees, 0)
	add_child(cow)
	var body: MeshInstance3D = _add_painted(cow, "Body", _sphere(0.6), Vector3(0, 1.0, 0), PaintedFace.WALL, COW_WHITE)
	body.scale = Vector3(0.8, 0.75, 1.45)
	var spot: MeshInstance3D = _add_painted(cow, "Spot", _sphere(0.4), Vector3(0.28, 1.2, -0.25), PaintedFace.WALL, COW_SPOT)
	spot.scale = Vector3(0.7, 0.7, 1.0)
	_add_painted(cow, "Head", _sphere(0.33), Vector3(0, 1.2, 1.0), PaintedFace.WALL, COW_WHITE)
	_add_painted(cow, "Muzzle", _sphere(0.2), Vector3(0, 1.08, 1.28), PaintedFace.WALL, COW_MUZZLE)
	_add_painted(cow, "HornLeft", _cyl(0.0, 0.05, 0.25), Vector3(-0.2, 1.55, 0.95), PaintedFace.WALL, Palette.PAPER)
	_add_painted(cow, "HornRight", _cyl(0.0, 0.05, 0.25), Vector3(0.2, 1.55, 0.95), PaintedFace.WALL, Palette.PAPER)
	for i: int in 4:
		_add_painted(cow, "Leg%d" % i, _cyl(0.1, 0.09, 0.7), Vector3(-0.3 if i % 2 == 0 else 0.3, 0.35, -0.6 if i < 2 else 0.6), PaintedFace.WALL, COW_WHITE)


func _build_milk_can(can_name: String, at: Vector3) -> void:
	var milk_can := Node3D.new()
	milk_can.name = can_name
	milk_can.position = at
	add_child(milk_can)
	_add_painted(milk_can, "Body", _cyl(0.22, 0.26, 0.7), Vector3(0, 0.35, 0), PaintedFace.WALL, MILK_CAN)
	_add_painted(milk_can, "Neck", _cyl(0.14, 0.2, 0.18), Vector3(0, 0.79, 0), PaintedFace.WALL, MILK_CAN)
	_add_painted(milk_can, "Lid", _cyl(0.17, 0.17, 0.06), Vector3(0, 0.91, 0), PaintedFace.WALL, Palette.TERRACOTTA)


func _build_trough(at: Vector3) -> void:
	var trough := Node3D.new()
	trough.name = "Trough"
	trough.position = at
	add_child(trough)
	_add_painted(trough, "Box", _box(Vector3(1.8, 0.5, 0.6)), Vector3(0, 0.25, 0), PaintedFace.WALL, WOOD_DARK, PLANKS)
	_add_painted(trough, "Water", _box(Vector3(1.6, 0.04, 0.4)), Vector3(0, 0.5, 0), PaintedFace.GROUND, Palette.RIVER_BLUE)
