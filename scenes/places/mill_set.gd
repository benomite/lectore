class_name MillSet
extends ShapedPlaceSet
## Le décor du moulin de Basile : un ruisseau, une grande roue à aubes, la meule, des sacs de grain
## et une charrette. Formes simples aux couleurs de `Palette`, sans texte. Le moulin se tient à gauche
## de l'écran, le cadre de l'exercice reste libre à droite.

const WOOD: Color = Color("#8A6240")
const WOOD_DARK: Color = Color("#6E5238")
const STONE: Color = Color("#A9A397")
const SACK: Color = Color("#E6D7B5")
const GRAIN: Color = Color("#D9A93F")
const WHEEL_POSITION: Vector3 = Vector3(-6.2, 2.0, -3.0)
const WHEEL_RADIUS: float = 2.0
const PADDLES: int = 8
const SPOKES: int = 4
const SACK_SPOTS: Array[Vector3] = [Vector3(-3.4, 0.0, -2.4), Vector3(-2.7, 0.0, -2.6), Vector3(-3.0, 0.0, -1.7), Vector3(-2.0, 0.0, -2.2)]


func _ready() -> void:
	super()
	_build_mill()


func _build_mill() -> void:
	_lay_meadow()
	_build_stream()
	_build_wheel()
	_build_millstone(Vector3(-4.6, 0.0, -0.6))
	for i: int in SACK_SPOTS.size():
		_build_sack("Sack%d" % (i + 1), SACK_SPOTS[i], 15.0 * i)
	_build_cart(Vector3(-7.4, 0.0, 0.6))


func _build_stream() -> void:
	var water: MeshInstance3D = _add_part(self, "Stream", _box(Vector3(2.2, 0.04, 21)), Vector3(-6.2, 0.02, -4.0), Palette.RIVER_BLUE)
	water.material_override = _tinted(PaintedFace.GROUND, Palette.RIVER_BLUE)


func _build_wheel() -> void:
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = WHEEL_POSITION
	add_child(wheel)
	_add_part(wheel, "Axle", _cyl(0.18, 0.18, 1.6), Vector3.ZERO, WOOD_DARK, Vector3(90, 0, 0))
	for i: int in SPOKES:
		_add_part(wheel, "Spoke%d" % i, _box(Vector3(WHEEL_RADIUS * 2.0, 0.14, 0.14)), Vector3.ZERO, WOOD, Vector3(0, 0, 180.0 * i / SPOKES))
	for i: int in PADDLES:
		var angle: float = TAU * i / PADDLES
		_add_part(wheel, "Paddle%d" % i, _box(Vector3(0.14, 0.5, 1.2)), Vector3(cos(angle), sin(angle), 0) * WHEEL_RADIUS, WOOD_DARK, Vector3(0, 0, rad_to_deg(angle)))


func _build_millstone(at: Vector3) -> void:
	var millstone := Node3D.new()
	millstone.name = "Millstone"
	millstone.position = at
	add_child(millstone)
	_add_part(millstone, "Base", _cyl(0.9, 0.9, 0.3), Vector3(0, 0.15, 0), STONE)
	_add_part(millstone, "Wheel", _cyl(0.8, 0.8, 0.25), Vector3(0, 0.43, 0), STONE.lightened(0.15))
	_add_part(millstone, "Heap", _sphere(0.3), Vector3(0, 0.6, 0), GRAIN)


func _build_sack(sack_name: String, at: Vector3, yaw_degrees: float) -> void:
	var sack := Node3D.new()
	sack.name = sack_name
	sack.position = at
	sack.rotation_degrees = Vector3(0, yaw_degrees, 0)
	add_child(sack)
	_add_part(sack, "Body", _cyl(0.28, 0.4, 0.8), Vector3(0, 0.4, 0), SACK)
	_add_part(sack, "Neck", _cyl(0.1, 0.16, 0.18), Vector3(0, 0.88, 0), SACK.darkened(0.1))
	_add_part(sack, "Tie", _cyl(0.17, 0.17, 0.05), Vector3(0, 0.78, 0), Palette.TERRACOTTA)


func _build_cart(at: Vector3) -> void:
	var cart := Node3D.new()
	cart.name = "Cart"
	cart.position = at
	add_child(cart)
	_add_part(cart, "Bed", _box(Vector3(1.8, 0.2, 1.0)), Vector3(0, 0.6, 0), WOOD)
	_add_part(cart, "Back", _box(Vector3(1.8, 0.4, 0.08)), Vector3(0, 0.9, -0.5), WOOD_DARK)
	_add_part(cart, "Front", _box(Vector3(1.8, 0.4, 0.08)), Vector3(0, 0.9, 0.5), WOOD_DARK)
	_add_part(cart, "WheelLeft", _cyl(0.4, 0.4, 0.1), Vector3(0, 0.4, -0.58), WOOD_DARK, Vector3(90, 0, 0))
	_add_part(cart, "WheelRight", _cyl(0.4, 0.4, 0.1), Vector3(0, 0.4, 0.58), WOOD_DARK, Vector3(90, 0, 0))
	_add_part(cart, "Load", _sphere(0.4), Vector3(0, 0.85, 0), GRAIN)
