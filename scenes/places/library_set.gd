class_name LibrarySet
extends ShapedPlaceSet
## Le décor de la bibliothèque de Mila : des étagères pleines de livres aux dos colorés (sans une lettre),
## une table de lecture avec sa lampe, une échelle et un globe. La bibliothèque se tient à gauche de
## l'écran, le cadre de l'exercice reste libre à droite.

const WOOD: Color = Color("#8A6240")
const WOOD_DARK: Color = Color("#6E5238")
const PLASTER_WASH: float = 0.65
const PLASTER_WASH_COLOR: Color = Color("#F6EBD6")
const PLASTER_TILE_SIZE: float = 4.0
const SPINES: Array[Color] = [Palette.TERRACOTTA, Palette.RIVER_BLUE, Palette.OCHRE, Color("#4F8A4A"), Color("#8B5E83"), Palette.SEPIA]
const SHELVES: Array[Vector3] = [Vector3(-7.2, 0.0, -3.0), Vector3(-4.6, 0.0, -3.0), Vector3(-2.0, 0.0, -3.0)]
const SHELF_LEVELS: int = 4
const BOOKS_PER_LEVEL: int = 9


func _ready() -> void:
	super()
	_build_walls()
	for i: int in SHELVES.size():
		_build_shelf("Shelf%d" % (i + 1), SHELVES[i], i)
	_build_reading_table(Vector3(-4.8, 0.0, -0.3))
	_build_ladder(Vector3(-6.0, 0.0, -2.75))
	_build_globe(Vector3(-2.6, 0.0, -0.4))


func books() -> Array[Node]:
	return find_children("Book*", "MeshInstance3D", true, false)


func _build_walls() -> void:
	_paint(_add_part(self, "Floor", _box(Vector3(24, 0.2, 10)), Vector3(-2, -0.1, 1), floor_color), PaintedFace.WALL, PLANKS)
	_paint(_add_part(self, "Wall", _box(Vector3(24, 6, 0.2)), Vector3(-2, 3, -3.4), wall_color), PaintedFace.WALL)
	var plaster: ShaderMaterial = (get_node("Wall") as MeshInstance3D).material_override as ShaderMaterial
	plaster.set_shader_parameter(&"wash", PLASTER_WASH)
	plaster.set_shader_parameter(&"wash_color", PLASTER_WASH_COLOR)
	plaster.set_shader_parameter(&"tile_size", PLASTER_TILE_SIZE)


func _build_shelf(shelf_name: String, at: Vector3, seed_offset: int) -> void:
	var shelf := Node3D.new()
	shelf.name = shelf_name
	shelf.position = at
	add_child(shelf)
	_add_part(shelf, "Frame", _box(Vector3(2.2, 3.4, 0.5)), Vector3(0, 1.7, 0), WOOD_DARK)
	for level: int in SHELF_LEVELS:
		var y: float = 0.5 + 0.8 * level
		_add_part(shelf, "Board%d" % level, _box(Vector3(2.2, 0.08, 0.6)), Vector3(0, y - 0.05, 0.02), WOOD)
		for i: int in BOOKS_PER_LEVEL:
			var height: float = 0.5 + 0.06 * ((i + level) % 4)
			_add_part(shelf, "Book%d_%d" % [level, i], _box(Vector3(0.18, height, 0.34)), Vector3(-0.92 + 0.23 * i, y + height * 0.5 - 0.01, 0.1), SPINES[(i + level + seed_offset) % SPINES.size()])


func _build_reading_table(at: Vector3) -> void:
	var table := Node3D.new()
	table.name = "ReadingTable"
	table.position = at
	add_child(table)
	_add_part(table, "Top", _box(Vector3(2.0, 0.1, 1.0)), Vector3(0, 0.85, 0), WOOD)
	for i: int in 4:
		_add_part(table, "Leg%d" % i, _box(Vector3(0.1, 0.8, 0.1)), Vector3(-0.9 if i % 2 == 0 else 0.9, 0.4, -0.4 if i < 2 else 0.4), WOOD_DARK)
	_add_part(table, "OpenBookLeft", _box(Vector3(0.5, 0.05, 0.4)), Vector3(-0.3, 0.93, 0.1), Palette.PAPER, Vector3(0, 8, 0))
	_add_part(table, "OpenBookRight", _box(Vector3(0.5, 0.05, 0.4)), Vector3(0.22, 0.93, 0.1), Palette.PAPER, Vector3(0, -8, 0))
	_add_part(table, "LampFoot", _cyl(0.1, 0.12, 0.05), Vector3(0.7, 0.92, -0.2), WOOD_DARK)
	_add_part(table, "LampStem", _cyl(0.025, 0.025, 0.4), Vector3(0.7, 1.15, -0.2), WOOD_DARK)
	_add_part(table, "LampShade", _cyl(0.1, 0.22, 0.2), Vector3(0.7, 1.45, -0.2), Palette.OCHRE)


func _build_ladder(at: Vector3) -> void:
	var ladder := Node3D.new()
	ladder.name = "Ladder"
	ladder.position = at
	ladder.rotation_degrees = Vector3(-12, 0, 0)
	add_child(ladder)
	_add_part(ladder, "SideLeft", _box(Vector3(0.08, 3.0, 0.08)), Vector3(-0.3, 1.5, 0), WOOD)
	_add_part(ladder, "SideRight", _box(Vector3(0.08, 3.0, 0.08)), Vector3(0.3, 1.5, 0), WOOD)
	for i: int in 6:
		_add_part(ladder, "Rung%d" % i, _box(Vector3(0.6, 0.06, 0.06)), Vector3(0, 0.4 + 0.5 * i, 0), WOOD)


func _build_globe(at: Vector3) -> void:
	var globe := Node3D.new()
	globe.name = "Globe"
	globe.position = at
	add_child(globe)
	_add_part(globe, "Foot", _cyl(0.2, 0.28, 0.08), Vector3(0, 0.04, 0), WOOD_DARK)
	_add_part(globe, "Stand", _cyl(0.04, 0.04, 0.7), Vector3(0, 0.4, 0), WOOD_DARK)
	_add_part(globe, "Sphere", _sphere(0.4), Vector3(0, 1.0, 0), Palette.RIVER_BLUE)
	_add_part(globe, "Land", _sphere(0.3), Vector3(0.18, 1.05, 0.15), Color("#4F8A4A"))
