class_name MillSet
extends ShapedPlaceSet

const WATER_SHADER: Shader = preload("res://shaders/water_flow.gdshader")
const STONE_WALL: Texture2D = preload("res://assets/art/faces/wall_stone_v1.png")
const WOOD: Color = Color("#8A6240")
const WOOD_DARK: Color = Color("#6E5238")
const STONE: Color = Color("#C9C2B2")
const STONE_DARK: Color = Color("#A9A397")
const SACK: Color = Color("#E6D7B5")
const GRAIN: Color = Color("#D9A93F")
const HOUSE_CENTER: Vector3 = Vector3(-4.6, 0.0, -4.2)
const HOUSE_SIZE: Vector3 = Vector3(3.6, 2.6, 2.8)
const DOOR_X: float = -3.6
const WHEEL_POSITION: Vector3 = Vector3(-6.0, 1.3, -2.3)
const WHEEL_RADIUS: float = 1.3
const WHEEL_TURNS_PER_SECOND: float = 0.12
const PADDLES: int = 10
const SPOKES: int = 4
const STREAM_FROM_X: float = -9.5
const STREAM_TO_X: float = -4.6
const STREAM_Z: float = -1.7
const SACK_SPOTS: Array[Vector3] = [Vector3(-3.1, 0.0, -2.3), Vector3(-2.65, 0.0, -1.9), Vector3(-3.3, 0.0, -1.7), Vector3(-2.5, 0.0, -2.45)]
const ROCK_SPOTS: Array[Vector3] = [Vector3(-8.0, 0.0, -0.7), Vector3(-6.9, 0.0, -0.55), Vector3(-5.2, 0.0, -0.75), Vector3(-7.7, 0.0, -2.8), Vector3(-5.0, 0.0, -2.75)]

var _flow_time: float = 0.0
var _water: ShaderMaterial
var _wheel: Node3D


func _ready() -> void:
	super()
	_build_mill()


func _process(delta: float) -> void:
	_flow_time += delta
	_water.set_shader_parameter(&"flow_time", _flow_time)
	_wheel.rotation.z -= TAU * WHEEL_TURNS_PER_SECOND * delta


func _build_mill() -> void:
	_lay_meadow()
	_build_house()
	_build_stream()
	_build_wheel()
	for i: int in SACK_SPOTS.size():
		_build_sack("Sack%d" % (i + 1), SACK_SPOTS[i], 15.0 * i)
	for i: int in ROCK_SPOTS.size():
		_add_painted(self, "Rock%d" % (i + 1), _sphere(0.32 + 0.06 * (i % 3)), ROCK_SPOTS[i] + Vector3(0, 0.1, 0), PaintedFace.WALL, STONE_DARK, STONE_WALL)
	_build_cart(Vector3(-2.7, 0.0, -0.1))


func _build_house() -> void:
	var house := Node3D.new()
	house.name = "House"
	house.position = HOUSE_CENTER
	add_child(house)
	var front: float = HOUSE_SIZE.z * 0.5
	_add_painted(house, "Walls", _box(HOUSE_SIZE), Vector3(0, HOUSE_SIZE.y * 0.5, 0), PaintedFace.WALL, STONE, STONE_WALL)
	var roof: MeshInstance3D = _add_painted(house, "Roof", _prism(Vector3(HOUSE_SIZE.z + 0.9, 1.5, HOUSE_SIZE.x + 0.8)), Vector3(0, HOUSE_SIZE.y + 0.75, 0), PaintedFace.ROOF, Palette.TERRACOTTA)
	roof.rotation_degrees = Vector3(0, 90, 0)
	_add_painted(house, "Plinth", _box(Vector3(HOUSE_SIZE.x + 0.2, 0.4, HOUSE_SIZE.z + 0.2)), Vector3(0, 0.2, 0), PaintedFace.WALL, STONE_DARK, STONE_WALL)
	_add_painted(house, "Door", _box(Vector3(0.95, 1.75, 0.1)), Vector3(DOOR_X - HOUSE_CENTER.x, 0.95, front + 0.04), PaintedFace.WALL, WOOD_DARK, PLANKS)
	_add_painted(house, "DoorLintel", _box(Vector3(1.25, 0.18, 0.16)), Vector3(DOOR_X - HOUSE_CENTER.x, 1.9, front + 0.06), PaintedFace.WALL, STONE_DARK, STONE_WALL)
	_add_painted(house, "Step", _box(Vector3(1.3, 0.16, 0.5)), Vector3(DOOR_X - HOUSE_CENTER.x, 0.08, front + 0.3), PaintedFace.WALL, STONE_DARK, STONE_WALL)
	_add_painted(house, "Window", _box(Vector3(0.5, 0.45, 0.08)), Vector3(1.0, 2.25, front + 0.03), PaintedFace.WALL, Palette.RIVER_BLUE.darkened(0.2))
	_add_painted(house, "WindowShutterLeft", _box(Vector3(0.25, 0.45, 0.1)), Vector3(0.62, 2.25, front + 0.05), PaintedFace.WALL, WOOD, PLANKS)
	_add_painted(house, "WindowShutterRight", _box(Vector3(0.25, 0.45, 0.1)), Vector3(1.38, 2.25, front + 0.05), PaintedFace.WALL, WOOD, PLANKS)
	_add_painted(house, "Chimney", _box(Vector3(0.5, 1.2, 0.5)), Vector3(-0.9, HOUSE_SIZE.y + 1.3, -0.3), PaintedFace.WALL, STONE_DARK, STONE_WALL)


func _build_stream() -> void:
	var water: MeshInstance3D = _add_part(self, "Stream", _box(Vector3(STREAM_TO_X - STREAM_FROM_X, 0.06, 1.9)), Vector3((STREAM_FROM_X + STREAM_TO_X) * 0.5, 0.03, STREAM_Z), Palette.RIVER_BLUE)
	_water = ShaderMaterial.new()
	_water.shader = WATER_SHADER
	_water.set_shader_parameter(&"flow_time", _flow_time)
	water.material_override = _water
	_add_painted(self, "Sluice", _box(Vector3(0.5, 0.5, 1.9)), Vector3(STREAM_TO_X + 0.2, 0.25, STREAM_Z), PaintedFace.WALL, STONE_DARK, STONE_WALL)
	for side: int in 2:
		var z: float = STREAM_Z + (0.98 if side == 0 else -0.98)
		_add_painted(self, "Bank%d" % side, _box(Vector3(STREAM_TO_X - STREAM_FROM_X, 0.16, 0.22)), Vector3((STREAM_FROM_X + STREAM_TO_X) * 0.5, 0.08, z), PaintedFace.GROUND, Palette.LINDEN.darkened(0.15), EARTH)


func _build_wheel() -> void:
	_wheel = Node3D.new()
	_wheel.name = "Wheel"
	_wheel.position = WHEEL_POSITION
	add_child(_wheel)
	_add_painted(self, "Axle", _cyl(0.16, 0.16, 0.9), WHEEL_POSITION + Vector3(0, 0, -0.1), PaintedFace.WALL, WOOD_DARK, PLANKS, Vector3(90, 0, 0))
	_add_painted(_wheel, "Hub", _cyl(0.3, 0.3, 0.7), Vector3.ZERO, PaintedFace.WALL, WOOD_DARK, PLANKS, Vector3(90, 0, 0))
	for i: int in SPOKES:
		_add_painted(_wheel, "Spoke%d" % i, _box(Vector3(WHEEL_RADIUS * 2.0, 0.14, 0.14)), Vector3.ZERO, PaintedFace.WALL, WOOD, PLANKS, Vector3(0, 0, 180.0 * i / SPOKES))
		_add_painted(_wheel, "SpokeBack%d" % i, _box(Vector3(WHEEL_RADIUS * 2.0, 0.14, 0.14)), Vector3(0, 0, 0.5), PaintedFace.WALL, WOOD, PLANKS, Vector3(0, 0, 180.0 * i / SPOKES))
	for i: int in PADDLES:
		var angle: float = TAU * i / PADDLES
		_add_painted(_wheel, "Paddle%d" % i, _box(Vector3(0.12, 0.45, 0.9)), Vector3(cos(angle), sin(angle), 0.25) * Vector3(WHEEL_RADIUS, WHEEL_RADIUS, 1.0), PaintedFace.WALL, WOOD_DARK, PLANKS, Vector3(0, 0, rad_to_deg(angle)))
	for side: int in 2:
		_add_painted(_wheel, "Rim%d" % side, _torus(WHEEL_RADIUS - 0.05, WHEEL_RADIUS + 0.05), Vector3(0, 0, -0.2 + 0.9 * side), PaintedFace.WALL, WOOD, PLANKS, Vector3(90, 0, 0))


func _build_sack(sack_name: String, at: Vector3, yaw_degrees: float) -> void:
	var sack := Node3D.new()
	sack.name = sack_name
	sack.position = at
	sack.rotation_degrees = Vector3(0, yaw_degrees, 0)
	add_child(sack)
	var body: MeshInstance3D = _add_painted(sack, "Body", _sphere(0.4), Vector3(0, 0.4, 0), PaintedFace.WALL, SACK)
	body.scale = Vector3(0.85, 1.0, 0.8)
	_add_painted(sack, "Neck", _cyl(0.1, 0.16, 0.18), Vector3(0, 0.88, 0), PaintedFace.WALL, SACK.darkened(0.1))
	_add_painted(sack, "Tie", _cyl(0.17, 0.17, 0.05), Vector3(0, 0.78, 0), PaintedFace.WALL, Palette.TERRACOTTA)


func _build_cart(at: Vector3) -> void:
	var cart := Node3D.new()
	cart.name = "Cart"
	cart.position = at
	cart.rotation_degrees = Vector3(0, -20, 0)
	add_child(cart)
	_add_painted(cart, "Bed", _box(Vector3(1.8, 0.2, 1.0)), Vector3(0, 0.6, 0), PaintedFace.WALL, WOOD, PLANKS)
	_add_painted(cart, "Back", _box(Vector3(1.8, 0.4, 0.08)), Vector3(0, 0.9, -0.5), PaintedFace.WALL, WOOD_DARK, PLANKS)
	_add_painted(cart, "Front", _box(Vector3(1.8, 0.4, 0.08)), Vector3(0, 0.9, 0.5), PaintedFace.WALL, WOOD_DARK, PLANKS)
	_add_painted(cart, "WheelLeft", _cyl(0.4, 0.4, 0.1), Vector3(0, 0.4, -0.58), PaintedFace.WALL, WOOD_DARK, PLANKS, Vector3(90, 0, 0))
	_add_painted(cart, "WheelRight", _cyl(0.4, 0.4, 0.1), Vector3(0, 0.4, 0.58), PaintedFace.WALL, WOOD_DARK, PLANKS, Vector3(90, 0, 0))
	_add_painted(cart, "Load", _sphere(0.4), Vector3(0, 0.85, 0), PaintedFace.FOLIAGE, GRAIN)
