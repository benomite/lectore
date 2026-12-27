class_name FarmSet
extends ShapedPlaceSet
## Le décor de la ferme de Rose : un enclos avec une vache, des bottes de foin, des bidons de lait et
## un abreuvoir. Formes simples aux couleurs de `Palette`, sans texte. La ferme se tient à gauche de
## l'écran, le cadre de l'exercice reste libre à droite.

const WOOD: Color = Color("#9C7550")
const WOOD_DARK: Color = Color("#6E5238")
const HAY: Color = Color("#D9B655")
const HAY_DARK: Color = Color("#B8923A")
const COW_WHITE: Color = Color("#F4ECDD")
const COW_SPOT: Color = Color("#4A3A30")
const COW_MUZZLE: Color = Color("#E3A9A0")
const MILK_CAN: Color = Color("#B9BEC2")
const WATER: Color = Palette.RIVER_BLUE
const HAY_BALES: Array[Vector3] = [Vector3(-7.2, 0.0, -2.4), Vector3(-5.9, 0.0, -2.6), Vector3(-6.6, 0.0, -2.4)]
const MILK_CAN_SPOTS: Array[Vector3] = [Vector3(-2.6, 0.0, -1.6), Vector3(-2.0, 0.0, -1.8), Vector3(-2.3, 0.0, -1.0)]
const FENCE_POSTS: int = 14


func _ready() -> void:
	super()
	_build_farm()


func _build_farm() -> void:
	_lay_meadow()
	_build_fence()
	for i: int in HAY_BALES.size():
		_build_hay_bale("HayBale%d" % (i + 1), HAY_BALES[i], i)
	_build_cow(Vector3(-4.3, 0.0, -0.4), 20.0)
	for i: int in MILK_CAN_SPOTS.size():
		_build_milk_can("MilkCan%d" % (i + 1), MILK_CAN_SPOTS[i])
	_build_trough(Vector3(-5.6, 0.0, 1.4))


func _build_fence() -> void:
	var fence := Node3D.new()
	fence.name = "Fence"
	add_child(fence)
	for i: int in FENCE_POSTS:
		_paint(_add_part(fence, "Post%d" % i, _box(Vector3(0.14, 1.1, 0.1)), Vector3(-9.0 + i, 0.55, -3.3), WOOD), PaintedFace.WALL, PLANKS)
	_paint(_add_part(fence, "RailTop", _box(Vector3(FENCE_POSTS, 0.1, 0.06)), Vector3(-9.0 + FENCE_POSTS * 0.5, 0.9, -3.22), WOOD_DARK), PaintedFace.WALL, PLANKS)
	_paint(_add_part(fence, "RailLow", _box(Vector3(FENCE_POSTS, 0.1, 0.06)), Vector3(-9.0 + FENCE_POSTS * 0.5, 0.4, -3.22), WOOD_DARK), PaintedFace.WALL, PLANKS)


func _build_hay_bale(bale_name: String, at: Vector3, stack: int) -> void:
	var bale := Node3D.new()
	bale.name = bale_name
	bale.position = at + Vector3(0, 0.0 if stack < 2 else 0.9, 0)
	add_child(bale)
	_add_part(bale, "Body", _box(Vector3(1.1, 0.85, 0.8)), Vector3(0, 0.425, 0), HAY)
	_add_part(bale, "Band", _box(Vector3(0.1, 0.87, 0.82)), Vector3(0, 0.435, 0), HAY_DARK)


func _build_cow(at: Vector3, yaw_degrees: float) -> void:
	var cow := Node3D.new()
	cow.name = "Cow"
	cow.position = at
	cow.rotation_degrees = Vector3(0, yaw_degrees, 0)
	add_child(cow)
	_add_part(cow, "Body", _box(Vector3(0.9, 0.8, 1.7)), Vector3(0, 1.0, 0), COW_WHITE)
	_add_part(cow, "Spot", _box(Vector3(0.92, 0.4, 0.6)), Vector3(0, 1.15, -0.3), COW_SPOT)
	_add_part(cow, "Head", _box(Vector3(0.6, 0.55, 0.6)), Vector3(0, 1.2, 1.1), COW_WHITE)
	_add_part(cow, "Muzzle", _box(Vector3(0.45, 0.25, 0.2)), Vector3(0, 1.05, 1.45), COW_MUZZLE)
	_add_part(cow, "HornLeft", _cyl(0.0, 0.05, 0.25), Vector3(-0.22, 1.55, 1.0), Palette.PAPER)
	_add_part(cow, "HornRight", _cyl(0.0, 0.05, 0.25), Vector3(0.22, 1.55, 1.0), Palette.PAPER)
	for i: int in 4:
		_add_part(cow, "Leg%d" % i, _box(Vector3(0.18, 0.7, 0.18)), Vector3(-0.3 if i % 2 == 0 else 0.3, 0.35, -0.6 if i < 2 else 0.6), COW_WHITE)


func _build_milk_can(can_name: String, at: Vector3) -> void:
	var milk_can := Node3D.new()
	milk_can.name = can_name
	milk_can.position = at
	add_child(milk_can)
	_add_part(milk_can, "Body", _cyl(0.22, 0.26, 0.7), Vector3(0, 0.35, 0), MILK_CAN)
	_add_part(milk_can, "Neck", _cyl(0.14, 0.2, 0.18), Vector3(0, 0.79, 0), MILK_CAN)
	_add_part(milk_can, "Lid", _cyl(0.17, 0.17, 0.06), Vector3(0, 0.91, 0), Palette.TERRACOTTA)


func _build_trough(at: Vector3) -> void:
	var trough := Node3D.new()
	trough.name = "Trough"
	trough.position = at
	add_child(trough)
	_add_part(trough, "Box", _box(Vector3(1.8, 0.5, 0.6)), Vector3(0, 0.25, 0), WOOD_DARK)
	var water: MeshInstance3D = _add_part(trough, "Water", _box(Vector3(1.6, 0.04, 0.4)), Vector3(0, 0.5, 0), WATER)
	water.material_override = _tinted(PaintedFace.GROUND, WATER)
