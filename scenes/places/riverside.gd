class_name RiversideSet
extends PlaceSet
## Le décor de Zoé, la peintre (#160) : sa rive, son chevalet et ses pots de couleurs vives.
## Le monde est peint aux couleurs de `Palette` ; seules les peintures de Zoé sortent de la palette
## (ses pots), pour qu'on reconnaisse son coin d'un coup d'œil. Aucun texte n'est dessiné ici.
## Repère : la caméra regarde vers -z ; l'eau est au fond, la rive et l'atelier devant.

## Les couleurs vives des pots de peinture de Zoé.
const PAINT_POTS: Array[Color] = [
	Color("#E4572E"), Color("#F2B134"), Color("#4FB0C6"), Color("#8A3FC0"), Color("#E86A9A"),
]
const FAR_BANK: Color = Color("#8FB07A")
const REED: Color = Color("#6E9A55")
const WOOD: Color = Palette.SEPIA
const CANVAS: Color = Color("#FBF7EE")


func _ready() -> void:
	super()
	_build_riverside()


func _build_riverside() -> void:
	# Le ciel au fond ; la berge d'en face et la rive de Zoé sont peintes comme la place (#259).
	_add_sky()
	_paint(_add_box("FarBank", Vector3(40, 1.2, 4), Vector3(0, 0.1, -11), FAR_BANK), PaintedFace.FOLIAGE)
	_paint(_add_box("Floor", Vector3(30, 0.3, 11), Vector3(0, -0.15, 3.5), Palette.LINDEN), PaintedFace.GROUND, GRASS)
	# L'eau, au fond, avec quelques reflets plus clairs.
	_add_box("Water", Vector3(40, 0.1, 6), Vector3(0, -0.12, -5), Palette.RIVER_BLUE)
	for i: int in 4:
		_add_box("Glint%d" % i, Vector3(1.4 + i * 0.3, 0.02, 0.12), Vector3(-4.5 + i * 3.1, -0.06, -4.2 - i * 0.7), Palette.PAPER)
	_build_reeds()
	_build_easel(Vector3(-4.3, 0, -0.3))
	_build_paint_table(Vector3(-3.4, 0, 1.3))
	_build_painter(inhabitant_spot_local())
	_build_stool(Vector3(-0.9, 0, 0.9))


func inhabitant_spot_local() -> Vector3:
	return ($InhabitantSpot as Marker3D).position


## Des touffes de roseaux le long de l'eau : de fins cylindres de hauteurs inégales.
func _build_reeds() -> void:
	var clumps: Array[float] = [-6.0, -4.9, -1.2, 0.4, 2.2, 4.1, 5.6]
	var n: int = 0
	for x: float in clumps:
		for k: int in 5:
			var h: float = 1.0 + 0.35 * float((k * 3 + n) % 4)
			_add_cylinder("Reed%d" % n, 0.035, h, Vector3(x + 0.12 * k - 0.24, h / 2.0, -2.1 + 0.08 * (k % 2)), REED)
			n += 1
		# Une quenouille au sommet de la plus haute tige.
		_add_cylinder("ReedHead%d" % n, 0.07, 0.3, Vector3(x, 1.55, -2.1), Palette.TERRACOTTA)
		n += 1


## Le chevalet : trois pieds de bois et, posée dessus, une toile peinte (sans lettres).
func _build_easel(at: Vector3) -> void:
	var easel := Node3D.new()
	easel.name = "Easel"
	easel.position = at
	add_child(easel)
	_add_box_to(easel, "LegLeft", Vector3(0.08, 2.2, 0.08), Vector3(-0.5, 1.1, 0.15), WOOD, Vector3(0, 0, 0.12))
	_add_box_to(easel, "LegRight", Vector3(0.08, 2.2, 0.08), Vector3(0.5, 1.1, 0.15), WOOD, Vector3(0, 0, -0.12))
	_add_box_to(easel, "LegBack", Vector3(0.08, 2.2, 0.08), Vector3(0, 1.1, -0.5), WOOD, Vector3(0.25, 0, 0))
	_add_box_to(easel, "Ledge", Vector3(1.4, 0.07, 0.2), Vector3(0, 0.75, 0.25), WOOD)
	_add_box_to(easel, "Canvas", Vector3(1.1, 1.4, 0.06), Vector3(0, 1.55, 0.2), CANVAS)
	# La peinture en cours : un ciel, une rive, des taches de couleur.
	_add_box_to(easel, "PaintSky", Vector3(0.95, 0.5, 0.02), Vector3(0, 1.95, 0.24), Palette.RIVER_BLUE)
	_add_box_to(easel, "PaintHill", Vector3(0.95, 0.3, 0.02), Vector3(0, 1.55, 0.24), Palette.LINDEN)
	_add_box_to(easel, "PaintSun", Vector3(0.22, 0.22, 0.02), Vector3(0.28, 2.0, 0.26), Palette.OCHRE)
	for i: int in PAINT_POTS.size():
		_add_box_to(easel, "Dab%d" % i, Vector3(0.14, 0.14, 0.02), Vector3(-0.4 + i * 0.2, 1.2 + 0.05 * (i % 2), 0.26), PAINT_POTS[i])


## Une caisse basse portant les pots de peinture, ouverts, aux couleurs vives.
func _build_paint_table(at: Vector3) -> void:
	var table := Node3D.new()
	table.name = "PaintTable"
	table.position = at
	add_child(table)
	_add_box_to(table, "Top", Vector3(2.4, 0.1, 0.8), Vector3(0, 0.55, 0), WOOD)
	_add_box_to(table, "LegLeft", Vector3(0.1, 0.55, 0.1), Vector3(-1.1, 0.27, 0), WOOD)
	_add_box_to(table, "LegRight", Vector3(0.1, 0.55, 0.1), Vector3(1.1, 0.27, 0), WOOD)
	for i: int in PAINT_POTS.size():
		var x: float = -0.95 + i * 0.47
		var pot: MeshInstance3D = _add_cylinder_to(table, "PaintPot%d" % i, 0.17, 0.26, Vector3(x, 0.73, 0.05 * (i % 2)), Palette.PAPER)
		pot.add_to_group("paint_pot")
		# La peinture, vive, affleure au bord du pot.
		_add_cylinder_to(table, "Paint%d" % i, 0.145, 0.04, Vector3(x, 0.87, 0.05 * (i % 2)), PAINT_POTS[i])


## Zoé se tient à son poste : blouse bleu rivière tachée, tête, béret terracotta, pinceau en main.
func _build_painter(spot: Vector3) -> void:
	var painter := Node3D.new()
	painter.name = "InhabitantFigure"
	painter.position = spot
	add_child(painter)
	_add_cylinder_to(painter, "Smock", 0.42, 1.1, Vector3(0, 0.75, 0), Palette.RIVER_BLUE)
	_add_cylinder_to(painter, "Skirt", 0.5, 0.25, Vector3(0, 0.3, 0), Palette.RIVER_BLUE)
	_add_sphere_to(painter, "Head", 0.26, Vector3(0, 1.58, 0), Color("#F1CDB0"))
	_add_cylinder_to(painter, "Beret", 0.3, 0.1, Vector3(0.04, 1.84, 0), Palette.TERRACOTTA)
	for i: int in 3:
		_add_sphere_to(painter, "Stain%d" % i, 0.07, Vector3(-0.2 + 0.2 * i, 0.9 + 0.12 * i, 0.38), PAINT_POTS[i])
	_add_cylinder_to(painter, "Brush", 0.02, 0.7, Vector3(0.5, 1.2, 0.2), WOOD).rotation = Vector3(0, 0, -0.5)
	_add_sphere_to(painter, "BrushTip", 0.05, Vector3(0.68, 1.52, 0.2), PAINT_POTS[0])


func _build_stool(at: Vector3) -> void:
	var stool := Node3D.new()
	stool.name = "Stool"
	stool.position = at
	add_child(stool)
	_add_cylinder_to(stool, "Seat", 0.3, 0.08, Vector3(0, 0.55, 0), Palette.OCHRE)
	_add_cylinder_to(stool, "Leg", 0.05, 0.55, Vector3(0, 0.27, 0), WOOD)


func _add_box_to(parent: Node3D, piece_name: String, size: Vector3, at: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	var mesh := BoxMesh.new()
	mesh.size = size
	piece.mesh = mesh
	piece.material_override = _material(color)
	piece.position = at
	piece.rotation = rot
	parent.add_child(piece)
	return piece


func _add_cylinder(piece_name: String, radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	return _add_cylinder_to(self, piece_name, radius, height, at, color)


func _add_cylinder_to(parent: Node3D, piece_name: String, radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	piece.mesh = mesh
	piece.material_override = _material(color)
	piece.position = at
	parent.add_child(piece)
	return piece


func _add_sphere_to(parent: Node3D, piece_name: String, radius: float, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	piece.mesh = mesh
	piece.material_override = _material(color)
	piece.position = at
	parent.add_child(piece)
	return piece
