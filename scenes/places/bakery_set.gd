class_name BakerySet
extends PlaceSet
## Le décor de la boulangerie de Mme Farine (#158) : le comptoir chargé de pains, des sacs de farine,
## un four à la bouche rougeoyante, des étagères de pains et de la poussière de farine qui flotte.
## On reconnaît une boulangerie d'un coup d'œil, sans un mot : aucune lettre dans le décor (invariant n°4).
## Tout est fait de volumes simples aux couleurs de la palette aquarelle, sans texture à produire.

const FLOUR: Color = Color("#F4ECDC")
const CRUST: Color = Color("#C98A4B")
const CRUST_DARK: Color = Color("#A8672F")
const BRICK: Color = Color("#B8654B")
const EMBER: Color = Color("#F2A03D")
const WOOD: Color = Color("#8A6240")
const APRON: Color = Color("#FBF7EE")

var _flour_dust: CPUParticles3D = null


func _ready() -> void:
	placeholder = false
	_build_walls()
	_build_oven()
	_build_shelves()
	_build_counter()
	_build_flour_sacks()
	_build_baker()
	_build_flour_dust()


## Les pains posés sur le comptoir et sur les étagères.
func breads() -> Array[Node]:
	return find_children("Bread*", "MeshInstance3D", true, false)


func flour_dust() -> CPUParticles3D:
	return _flour_dust


func _build_walls() -> void:
	# La boulangerie se tient dans le tiers gauche de l'écran (à gauche de `exercise_frame`) :
	# le sol et le mur sont larges, le reste est serré autour de x = -3.
	# Le sol dallé et l'enduit chaud du mur sont peints comme la place (#259), pas posés en aplats.
	_paint(_box(self, "Floor", Vector3(24, 0.2, 10), Vector3(-2, -0.1, 1), floor_color), PaintedFace.GROUND)
	_paint(_box(self, "Wall", Vector3(24, 5, 0.2), Vector3(-2, 2.5, -3.4), wall_color), PaintedFace.WALL)
	# Un lambris de bois au bas du mur, pour que le fond ne soit pas un aplat.
	_box(self, "Wainscot", Vector3(24, 1.1, 0.25), Vector3(-2, 0.55, -3.3), WOOD)
	# Un auvent rayé (bandes alternées), signe de commerce.
	for i: int in 5:
		var color: Color = Palette.TERRACOTTA if i % 2 == 0 else FLOUR
		_box(self, "Awning%d" % i, Vector3(0.8, 0.18, 1.0), Vector3(-5.2 + i * 0.8, 3.9, -2.8), color)


func _build_oven() -> void:
	var oven := Node3D.new()
	oven.name = "Oven"
	oven.position = Vector3(-5.1, 0, -2.6)
	add_child(oven)
	_box(oven, "Body", Vector3(1.8, 2.0, 1.4), Vector3(0, 1.0, 0), BRICK)
	_box(oven, "Arch", Vector3(1.0, 0.9, 0.1), Vector3(0, 0.95, 0.72), Palette.SEPIA)
	_box(oven, "Fire", Vector3(0.8, 0.7, 0.1), Vector3(0, 0.9, 0.74), EMBER)
	_cylinder(oven, "Chimney", 0.25, 0.3, 1.6, Vector3(-0.4, 2.8, -0.2), BRICK.darkened(0.15))
	# Une pelle de boulanger appuyée contre le flanc du four.
	_box(oven, "Peel", Vector3(0.08, 2.0, 0.04), Vector3(1.15, 1.0, 0.5), WOOD)
	_box(oven, "PeelBlade", Vector3(0.45, 0.4, 0.04), Vector3(1.15, 2.1, 0.5), WOOD.lightened(0.2))


func _build_shelves() -> void:
	for row: int in 2:
		var y: float = 2.1 + row * 1.0
		_box(self, "Shelf%d" % row, Vector3(2.6, 0.1, 0.6), Vector3(-3.1, y, -3.0), WOOD)
		for i: int in 5:
			var loaf: MeshInstance3D = _loaf(self, "BreadShelf%d_%d" % [row, i], 0.2 + 0.02 * (i % 2))
			loaf.position = Vector3(-4.1 + i * 0.5, y + 0.15, -3.0)


func _build_counter() -> void:
	var counter := Node3D.new()
	counter.name = "Counter"
	counter.position = Vector3(-3.0, 0, -0.8)
	add_child(counter)
	_box(counter, "Front", Vector3(3.0, 1.0, 0.9), Vector3(0, 0.5, 0), WOOD)
	_box(counter, "Top", Vector3(3.2, 0.12, 1.1), Vector3(0, 1.06, 0), Palette.PAPER)
	# Une corbeille de baguettes, des boules, une tourte : le pain sur le comptoir.
	_box(counter, "Basket", Vector3(1.0, 0.3, 0.5), Vector3(-1.0, 1.27, 0), CRUST_DARK.darkened(0.2))
	for i: int in 4:
		var baguette: MeshInstance3D = _loaf(counter, "BreadBaguette%d" % i, 0.09)
		baguette.scale = Vector3(1.0, 1.0, 5.5)
		baguette.position = Vector3(-1.0 + (i - 1.5) * 0.2, 1.62 + 0.04 * (i % 2), 0)
	for i: int in 3:
		var boule: MeshInstance3D = _loaf(counter, "BreadRound%d" % i, 0.22)
		boule.position = Vector3(-0.2 + i * 0.45, 1.28, 0.0)
	var tourte: MeshInstance3D = _loaf(counter, "BreadTourte", 0.3)
	tourte.position = Vector3(1.2, 1.33, 0.05)


func _build_flour_sacks() -> void:
	var sacks := Node3D.new()
	sacks.name = "FlourSacks"
	sacks.position = Vector3(-3.6, 0, -2.5)
	add_child(sacks)
	var spots: Array[Vector3] = [Vector3(0, 0.45, 0), Vector3(0.75, 0.4, 0.1), Vector3(0.35, 1.15, 0.0)]
	for i: int in spots.size():
		var sack: MeshInstance3D = _sphere(sacks, "Sack%d" % i, 0.5, FLOUR)
		sack.scale = Vector3(1.0, 0.9, 0.75)
		sack.position = spots[i]
		# Le col noué du sac.
		_cylinder(sacks, "SackNeck%d" % i, 0.08, 0.16, 0.22, spots[i] + Vector3(0, 0.5, 0), FLOUR.darkened(0.08))
		# Une bande colorée sur le sac (sans lettre).
		_box(sacks, "SackBand%d" % i, Vector3(0.7, 0.14, 0.4), spots[i] + Vector3(0, 0.02, 0.2), Palette.TERRACOTTA)


## Mme Farine, debout derrière le comptoir : tablier, toque, farine sur le nez.
func _build_baker() -> void:
	var spot: Vector3 = ($InhabitantSpot as Marker3D).position
	var baker := Node3D.new()
	baker.name = "InhabitantFigure"
	baker.position = spot
	add_child(baker)
	_cylinder(baker, "Dress", 0.42, 0.5, 1.2, Vector3(0, 0.6, 0), Palette.TERRACOTTA)
	_cylinder(baker, "Apron", 0.36, 0.44, 0.9, Vector3(0, 0.55, 0.12), APRON)
	_sphere(baker, "Head", 0.28, Color("#F0C9A8")).position = Vector3(0, 1.45, 0)
	_sphere(baker, "FlourNose", 0.05, FLOUR).position = Vector3(0, 1.45, 0.27)
	_cylinder(baker, "Toque", 0.3, 0.26, 0.4, Vector3(0, 1.85, 0), APRON)


## La farine qui flotte dans l'air, devant le four et le comptoir.
func _build_flour_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.name = "FlourDust"
	dust.amount = 60
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.local_coords = true
	dust.position = Vector3(-3.0, 2.2, 0.5)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.0, 1.6, 1.8)
	dust.direction = Vector3(0, -1, 0)
	dust.spread = 25.0
	dust.initial_velocity_min = 0.03
	dust.initial_velocity_max = 0.12
	dust.gravity = Vector3(0, -0.02, 0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	var mote := SphereMesh.new()
	mote.radius = 0.035
	mote.height = 0.07
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(FLOUR, 0.75)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote.material = material
	dust.mesh = mote
	add_child(dust)
	dust.emitting = true
	_flour_dust = dust


func _loaf(parent: Node, piece_name: String, radius: float) -> MeshInstance3D:
	var loaf: MeshInstance3D = _sphere(parent, piece_name, radius, CRUST)
	loaf.scale = Vector3(1.0, 0.7, 1.0)
	# Une croûte plus sombre, par-dessus, pour que le pain ne soit pas un aplat.
	var top: MeshInstance3D = _sphere(loaf, "Crust", radius * 0.8, CRUST_DARK)
	top.position = Vector3(0, radius * 0.25, 0)
	return loaf


func _box(parent: Node, piece_name: String, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent, piece_name, mesh, at, color)


func _cylinder(parent: Node, piece_name: String, top: float, bottom: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return _piece(parent, piece_name, mesh, at, color)


func _sphere(parent: Node, piece_name: String, radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _piece(parent, piece_name, mesh, Vector3.ZERO, color)


func _piece(parent: Node, piece_name: String, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.material_override = _material(color)
	piece.position = at
	parent.add_child(piece)
	return piece
