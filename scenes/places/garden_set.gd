class_name GardenSet
extends PlaceSet
## Le jardin de Papi Gaston (#159), le décor de la maison verte : des carrés de légumes, un poulailler
## et ses poules, les outils du vieux jardinier, une clôture et une haie derrière.
## Formes simples aux couleurs de `Palette` (docs/03), sans texte. Le plan de caméra place Gaston à
## gauche et laisse la droite à l'interface de l'exercice : les légumes y restent visibles autour du cadre.

const SOIL: Color = Color("#6B4F3A")
const GROUND_PATH: Color = Color("#D9C29A")
const WOOD: Color = Color("#9C7550")
const WOOD_DARK: Color = Color("#6E5238")
const STEEL: Color = Color("#8C8C86")
const HEDGE: Color = Color("#3F7A45")
const LEAF: Color = Color("#4F8A4A")
const CABBAGE: Color = Color("#9CC48A")
const CARROT: Color = Color("#E58A3C")
const TOMATO: Color = Color("#C8472F")
const HEN_WHITE: Color = Color("#F4ECDD")
const HEN_BROWN: Color = Color("#B8693A")
const COMB: Color = Color("#D3392F")
const SKIN: Color = Color("#E8B796")
const OVERALLS: Color = Color("#5E7FA3")
const STRAW: Color = Color("#E3C37A")

## Où les carrés de légumes et les poules sont posés (repères locaux du décor).
const BEDS: Array[Vector3] = [Vector3(1.6, 0.0, -1.9), Vector3(4.6, 0.0, -1.9), Vector3(2.4, 0.0, 0.3), Vector3(5.2, 0.0, 0.3)]
const HEN_SPOTS: Array[Vector3] = [Vector3(-4.0, 0.0, 1.0), Vector3(-3.1, 0.0, -0.9), Vector3(-5.2, 0.0, 0.7)]


func _ready() -> void:
	super()
	_build_garden()


func _build_garden() -> void:
	# L'herbe court jusqu'au ciel, derrière la haie : le plan de la caméra ne voit que le jardin (#259).
	_add_sky()
	_paint(_add_part(self, "Floor", _box(Vector3(40, 0.2, 21)), Vector3(0, -0.1, -4.0), floor_color), PaintedFace.GROUND, GRASS)
	_paint(_add_part(self, "Path", _box(Vector3(1.5, 0.03, 9)), Vector3(-1.0, 0.01, 1.0), GROUND_PATH), PaintedFace.GROUND, EARTH)
	_build_fence_and_hedge()
	for i: int in BEDS.size():
		_build_bed("VegetableBed%d" % (i + 1), BEDS[i], i)
	_build_hen_house(Vector3(-5.4, 0.0, -1.7))
	for i: int in HEN_SPOTS.size():
		_build_hen("Hen%d" % (i + 1), HEN_SPOTS[i], 40.0 + 70.0 * i, HEN_WHITE if i != 1 else HEN_BROWN)
	_build_tools()
	_build_gardener()


func _build_fence_and_hedge() -> void:
	var fence := Node3D.new()
	fence.name = "Fence"
	add_child(fence)
	for i: int in 15:
		var x: float = -7.0 + i
		_paint(_add_part(fence, "Post%d" % i, _box(Vector3(0.14, 1.1, 0.1)), Vector3(x, 0.55, -3.3), WOOD), PaintedFace.WALL, PLANKS)
	_paint(_add_part(fence, "RailTop", _box(Vector3(14.2, 0.1, 0.06)), Vector3(0, 0.9, -3.22), WOOD_DARK), PaintedFace.WALL, PLANKS)
	_paint(_add_part(fence, "RailLow", _box(Vector3(14.2, 0.1, 0.06)), Vector3(0, 0.4, -3.22), WOOD_DARK), PaintedFace.WALL, PLANKS)
	var hedge := Node3D.new()
	hedge.name = "Hedge"
	add_child(hedge)
	_paint(_add_part(hedge, "Body", _box(Vector3(16, 1.6, 1.0)), Vector3(0, 0.8, -4.2), HEDGE), PaintedFace.FOLIAGE)
	for i: int in 9:
		_paint(_add_part(hedge, "Bush%d" % i, _sphere(0.7), Vector3(-7.0 + 1.75 * i, 1.55, -4.2), HEDGE if i % 2 == 0 else LEAF), PaintedFace.FOLIAGE)
	# Deux tournesols derrière la clôture : on est chez un jardinier.
	for x: float in [2.6, 6.0]:
		var sunflower := Node3D.new()
		sunflower.name = "Sunflower"
		sunflower.position = Vector3(x, 0.0, -3.9)
		add_child(sunflower)
		_add_part(sunflower, "Stem", _cyl(0.04, 0.05, 2.4), Vector3(0, 1.2, 0), LEAF)
		_add_part(sunflower, "Petals", _cyl(0.4, 0.4, 0.06), Vector3(0, 2.45, 0.05), Palette.OCHRE, Vector3(90, 0, 0))
		_add_part(sunflower, "Heart", _cyl(0.2, 0.2, 0.1), Vector3(0, 2.45, 0.1), WOOD_DARK, Vector3(90, 0, 0))


## Un carré de terre rangé en rangs ; chaque carré a ses légumes (choux, carottes, tomates, poireaux).
func _build_bed(bed_name: String, at: Vector3, kind: int) -> void:
	var bed := Node3D.new()
	bed.name = bed_name
	bed.position = at
	add_child(bed)
	_paint(_add_part(bed, "Soil", _box(Vector3(2.6, 0.3, 1.2)), Vector3(0, 0.15, 0), SOIL), PaintedFace.GROUND, EARTH)
	_add_part(bed, "Border", _box(Vector3(2.8, 0.18, 1.4)), Vector3(0, 0.09, 0), WOOD_DARK)
	for row: int in 2:
		var z: float = -0.28 + 0.56 * row
		for col: int in 4:
			var x: float = -0.95 + 0.63 * col
			match kind % 4:
				0:  # choux
					_add_part(bed, "Cabbage", _sphere(0.24), Vector3(x, 0.45, z), CABBAGE if col % 2 == 0 else LEAF)
				1:  # carottes : un bouquet de fanes, une pointe orange qui dépasse
					_add_part(bed, "CarrotTop", _cyl(0.0, 0.2, 0.5), Vector3(x, 0.55, z), LEAF)
					_add_part(bed, "Carrot", _cyl(0.1, 0.07, 0.12), Vector3(x, 0.33, z + 0.12), CARROT)
				2:  # tomates sur leurs tuteurs
					_add_part(bed, "Stake", _cyl(0.025, 0.025, 1.1), Vector3(x, 0.8, z), WOOD)
					_add_part(bed, "Tomato", _sphere(0.11), Vector3(x + 0.1, 0.55 + 0.2 * (col % 2), z + 0.1), TOMATO)
					_add_part(bed, "Foliage", _sphere(0.2), Vector3(x, 0.6, z), LEAF)
				_:  # poireaux
					_add_part(bed, "Leek", _cyl(0.08, 0.08, 0.7), Vector3(x, 0.6, z), CABBAGE)
					_add_part(bed, "LeekLeaves", _cyl(0.2, 0.06, 0.3), Vector3(x, 1.05, z), LEAF)


func _build_hen_house(at: Vector3) -> void:
	var house := Node3D.new()
	house.name = "HenHouse"
	house.position = at
	add_child(house)
	_add_part(house, "Legs", _box(Vector3(1.6, 0.3, 1.2)), Vector3(0, 0.15, 0), WOOD_DARK)
	_paint(_add_part(house, "Walls", _box(Vector3(1.8, 1.2, 1.4)), Vector3(0, 0.9, 0), WOOD), PaintedFace.WALL, PLANKS)
	_paint(_add_part(house, "RoofLeft", _box(Vector3(1.2, 0.1, 1.7)), Vector3(-0.5, 1.75, 0), Palette.TERRACOTTA, Vector3(0, 0, 28)), PaintedFace.ROOF)
	_paint(_add_part(house, "RoofRight", _box(Vector3(1.2, 0.1, 1.7)), Vector3(0.5, 1.75, 0), Palette.TERRACOTTA, Vector3(0, 0, -28)), PaintedFace.ROOF)
	_add_part(house, "Hatch", _box(Vector3(0.45, 0.55, 0.05)), Vector3(0.1, 0.75, 0.72), Palette.SEPIA)
	_add_part(house, "Ramp", _box(Vector3(0.4, 0.05, 0.9)), Vector3(0.1, 0.3, 1.1), WOOD_DARK, Vector3(-18, 0, 0))
	_add_part(house, "NestBox", _box(Vector3(0.5, 0.4, 0.4)), Vector3(-1.1, 0.8, 0.2), WOOD_DARK)


func _build_hen(hen_name: String, at: Vector3, yaw_degrees: float, color: Color) -> void:
	var hen := Node3D.new()
	hen.name = hen_name
	hen.position = at
	hen.rotation_degrees = Vector3(0, yaw_degrees, 0)
	add_child(hen)
	var body: MeshInstance3D = _add_part(hen, "Body", _sphere(0.3), Vector3(0, 0.38, 0), color)
	body.scale = Vector3(0.9, 0.9, 1.2)
	_add_part(hen, "Tail", _box(Vector3(0.1, 0.3, 0.22)), Vector3(0, 0.55, -0.34), color, Vector3(30, 0, 0))
	_add_part(hen, "Head", _sphere(0.14), Vector3(0, 0.72, 0.28), color)
	_add_part(hen, "Comb", _box(Vector3(0.04, 0.1, 0.12)), Vector3(0, 0.88, 0.28), COMB)
	_add_part(hen, "Beak", _cyl(0.0, 0.05, 0.12), Vector3(0, 0.7, 0.42), Palette.OCHRE, Vector3(90, 0, 0))
	_add_part(hen, "LegLeft", _cyl(0.015, 0.015, 0.2), Vector3(-0.08, 0.1, 0.02), Palette.OCHRE)
	_add_part(hen, "LegRight", _cyl(0.015, 0.015, 0.2), Vector3(0.08, 0.1, 0.02), Palette.OCHRE)


func _build_tools() -> void:
	var barrow := Node3D.new()
	barrow.name = "Wheelbarrow"
	barrow.position = Vector3(-0.6, 0.0, -2.2)
	barrow.rotation_degrees = Vector3(0, 20, 0)
	add_child(barrow)
	_add_part(barrow, "Tub", _box(Vector3(0.9, 0.35, 0.6)), Vector3(0, 0.5, 0), STEEL)
	_add_part(barrow, "Wheel", _cyl(0.22, 0.22, 0.08), Vector3(0.55, 0.22, 0), WOOD_DARK, Vector3(90, 0, 0))
	_add_part(barrow, "HandleLeft", _cyl(0.025, 0.025, 0.9), Vector3(-0.7, 0.45, -0.22), WOOD, Vector3(0, 0, 80))
	_add_part(barrow, "HandleRight", _cyl(0.025, 0.025, 0.9), Vector3(-0.7, 0.45, 0.22), WOOD, Vector3(0, 0, 80))
	# Une récolte de poireaux et de choux dans la brouette.
	_add_part(barrow, "Harvest", _sphere(0.2), Vector3(0.1, 0.78, 0), CABBAGE)
	var rake := Node3D.new()
	rake.name = "Rake"
	rake.position = Vector3(0.9, 0.0, -3.0)
	add_child(rake)
	_add_part(rake, "Handle", _cyl(0.025, 0.025, 1.9), Vector3(0, 0.95, 0), WOOD, Vector3(-8, 0, 0))
	_add_part(rake, "Head", _box(Vector3(0.5, 0.05, 0.08)), Vector3(0, 0.05, 0.13), STEEL)
	var spade := Node3D.new()
	spade.name = "Spade"
	spade.position = Vector3(3.6, 0.0, -1.3)
	add_child(spade)
	_add_part(spade, "Handle", _cyl(0.025, 0.025, 1.3), Vector3(0, 0.95, 0), WOOD, Vector3(0, 0, 10))
	_add_part(spade, "Blade", _box(Vector3(0.24, 0.3, 0.04)), Vector3(-0.09, 0.4, 0), STEEL)
	var can := Node3D.new()
	can.name = "WateringCan"
	can.position = Vector3(-1.1, 0.0, 1.7)
	add_child(can)
	_add_part(can, "Tank", _cyl(0.2, 0.22, 0.4), Vector3(0, 0.2, 0), Palette.RIVER_BLUE)
	_add_part(can, "Spout", _cyl(0.03, 0.05, 0.5), Vector3(0.3, 0.35, 0), Palette.RIVER_BLUE, Vector3(0, 0, -55))
	_add_part(can, "Handle", _box(Vector3(0.04, 0.35, 0.06)), Vector3(-0.2, 0.3, 0), Palette.RIVER_BLUE, Vector3(0, 0, 25))


## Papi Gaston, à sa place : salopette, chapeau de paille, la moustache d'un vieux farceur.
## Il reste debout dans le décor ; ses réactions passent par la carte de l'habitant (inhabitant_card).
func _build_gardener() -> void:
	var figure := Node3D.new()
	figure.name = "InhabitantFigure"
	figure.position = ($InhabitantSpot as Marker3D).position
	add_child(figure)
	_add_part(figure, "Legs", _cyl(0.3, 0.32, 0.8), Vector3(0, 0.4, 0), OVERALLS)
	_add_part(figure, "Body", _cyl(0.34, 0.3, 0.8), Vector3(0, 1.1, 0), Palette.LINDEN)
	_add_part(figure, "Bib", _box(Vector3(0.4, 0.5, 0.05)), Vector3(0, 1.0, 0.3), OVERALLS)
	_add_part(figure, "Head", _sphere(0.24), Vector3(0, 1.75, 0), SKIN)
	_add_part(figure, "Mustache", _box(Vector3(0.3, 0.05, 0.06)), Vector3(0, 1.68, 0.22), HEN_WHITE)
	_add_part(figure, "HatBrim", _cyl(0.5, 0.5, 0.04), Vector3(0, 1.93, 0), STRAW)
	_add_part(figure, "HatTop", _cyl(0.24, 0.26, 0.2), Vector3(0, 2.05, 0), STRAW)
	_add_part(figure, "HatBand", _cyl(0.265, 0.265, 0.05), Vector3(0, 1.99, 0), Palette.TERRACOTTA)
	_add_part(figure, "Pitchfork", _cyl(0.02, 0.02, 1.8), Vector3(0.5, 0.9, 0.1), WOOD)


func _add_part(parent: Node3D, part_name: String, mesh: Mesh, at: Vector3, color: Color, rotation_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = part_name
	piece.mesh = mesh
	piece.material_override = _material(color)
	piece.position = at
	piece.rotation_degrees = rotation_deg
	parent.add_child(piece)
	return piece


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh
