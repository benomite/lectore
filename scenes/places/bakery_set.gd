class_name BakerySet
extends PlaceSet
## Le décor de la boulangerie de Mme Farine (#158) : le comptoir chargé de pains, des sacs de farine,
## un four à la bouche rougeoyante, des étagères de pains et de la poussière de farine qui flotte.
## On reconnaît une boulangerie d'un coup d'œil, sans un mot : aucune lettre dans le décor (invariant n°4).
## Tout est fait de volumes simples peints d'une face aquarelle du village (`PaintedFace`) : aucun aplat.

const STONE: Texture2D = preload("res://assets/art/faces/wall_stone_v1.png")
const PLASTER: Texture2D = preload("res://assets/art/faces/wall_plaster_v1.png")
const TILES: Texture2D = preload("res://assets/art/faces/roof_tiles_v1.png")

const FLOOR_BOARDS: Dictionary = {"kind": PaintedFace.WALL, "painting": PLANKS, "tint": FLOOR_BOARDS_TINT}
const WALL_PLASTER: Dictionary = {"kind": PaintedFace.WALL, "painting": null, "tint": Color.WHITE}
const FLOUR: Dictionary = {"kind": PaintedFace.FOLIAGE, "painting": PLASTER, "tint": Color("#F4ECDC")}
const FLOUR_NECK: Dictionary = {"kind": PaintedFace.FOLIAGE, "painting": PLASTER, "tint": Color("#DCD2C0")}
const CRUST: Dictionary = {"kind": PaintedFace.FOLIAGE, "painting": EARTH, "tint": Color("#E8B070")}
const CRUST_DARK: Dictionary = {"kind": PaintedFace.FOLIAGE, "painting": EARTH, "tint": Color("#C98A4B")}
const BRICK: Dictionary = {"kind": PaintedFace.WALL, "painting": STONE, "tint": Color("#E8A58C")}
const BRICK_DARK: Dictionary = {"kind": PaintedFace.WALL, "painting": STONE, "tint": Color("#C98570")}
const MOUTH: Dictionary = {"kind": PaintedFace.WALL, "painting": STONE, "tint": Color("#4A3A33")}
const EMBER: Dictionary = {"kind": PaintedFace.WALL, "painting": PLASTER, "tint": Color("#F2A03D")}
const WOOD: Dictionary = {"kind": PaintedFace.WALL, "painting": PLANKS, "tint": Color("#E6B98C"), "desaturate": 1.0}
const WOOD_LIGHT: Dictionary = {"kind": PaintedFace.WALL, "painting": PLANKS, "tint": Color("#F5D2A6"), "desaturate": 1.0}
const WOOD_DARK: Dictionary = {"kind": PaintedFace.WALL, "painting": PLANKS, "tint": Color("#BC8F66"), "desaturate": 1.0}
const COUNTER_TOP: Dictionary = {"kind": PaintedFace.WALL, "painting": PLASTER, "tint": Color("#FBF3E2")}
const STRIPE_RED: Dictionary = {"kind": PaintedFace.ROOF, "painting": TILES, "tint": Color("#F2C0A8")}
const STRIPE_CREAM: Dictionary = {"kind": PaintedFace.WALL, "painting": PLASTER, "tint": Color("#F4ECDC")}
const SACK_BAND: Dictionary = {"kind": PaintedFace.FOLIAGE, "painting": TILES, "tint": Color("#F2C0A8")}
const BRICK_DOME: Dictionary = {"kind": PaintedFace.FOLIAGE, "painting": STONE, "tint": Color("#F0B89E")}
const FLOOR_BOARDS_TINT: Color = Color(1.0, 0.8, 0.58)
const FLOOR_BOARDS_TILE_SIZE: float = 2.4
const PLASTER_WASH: float = 0.65
const PLASTER_WASH_COLOR: Color = Color("#F6EBD6")
const PLASTER_TILE_SIZE: float = 4.0

const FLOUR_DUST_COLOR: Color = Color("#F4ECDC")
const FLOUR_DUST_AMOUNT: int = 10
const FLOUR_DUST_ALPHA: float = 0.35

var _flour_dust: CPUParticles3D = null


func _ready() -> void:
	placeholder = false
	_build_walls()
	_build_oven()
	_build_shelves()
	_build_counter()
	_build_flour_sacks()
	_build_flour_dust()


## Les pains posés sur le comptoir et sur les étagères.
func breads() -> Array[Node]:
	return find_children("Bread*", "MeshInstance3D", true, false)


func flour_dust() -> CPUParticles3D:
	return _flour_dust


func _build_walls() -> void:
	# La boulangerie se tient dans le tiers gauche de l'écran (à gauche de `exercise_frame`) :
	# le sol et le mur sont larges, le reste est serré autour de x = -3.
	_box(self, "Floor", Vector3(24, 0.2, 10), Vector3(-2, -0.1, 1), FLOOR_BOARDS)
	_box(self, "Wall", Vector3(24, 5, 0.2), Vector3(-2, 2.5, -3.4), WALL_PLASTER)
	_warm_floor_boards(get_node("Floor") as MeshInstance3D)
	_calm_plaster(get_node("Wall") as MeshInstance3D)
	# Un lambris de bois au bas du mur, pour que le fond ne soit pas un aplat.
	_box(self, "Wainscot", Vector3(24, 1.1, 0.25), Vector3(-2, 0.55, -3.3), WOOD_DARK)
	# Un auvent rayé (bandes alternées), signe de commerce.
	for i: int in 5:
		var look: Dictionary = STRIPE_RED if i % 2 == 0 else STRIPE_CREAM
		_box(self, "Awning%d" % i, Vector3(0.8, 0.18, 1.0), Vector3(-5.2 + i * 0.8, 3.9, -2.8), look)


func _warm_floor_boards(floor_piece: MeshInstance3D) -> void:
	var boards: ShaderMaterial = floor_piece.material_override as ShaderMaterial
	boards.set_shader_parameter(&"tile_size", FLOOR_BOARDS_TILE_SIZE)


func _calm_plaster(wall_piece: MeshInstance3D) -> void:
	var plaster: ShaderMaterial = wall_piece.material_override as ShaderMaterial
	plaster.set_shader_parameter(&"wash", PLASTER_WASH)
	plaster.set_shader_parameter(&"wash_color", PLASTER_WASH_COLOR)
	plaster.set_shader_parameter(&"tile_size", PLASTER_TILE_SIZE)


func _build_oven() -> void:
	var oven := Node3D.new()
	oven.name = "Oven"
	oven.position = Vector3(-5.1, 0, -2.6)
	add_child(oven)
	_box(oven, "Body", Vector3(1.8, 1.6, 1.4), Vector3(0, 0.8, 0), BRICK)
	var dome: MeshInstance3D = _sphere(oven, "Dome", 0.9, BRICK_DOME)
	dome.scale = Vector3(1.0, 0.8, 0.78)
	dome.position = Vector3(0, 1.6, 0)
	_box(oven, "Arch", Vector3(1.0, 0.9, 0.1), Vector3(0, 0.75, 0.72), MOUTH)
	_box(oven, "Fire", Vector3(0.8, 0.7, 0.1), Vector3(0, 0.7, 0.74), EMBER)
	_cylinder(oven, "Chimney", 0.25, 0.3, 1.6, Vector3(-0.4, 2.6, -0.2), BRICK_DARK)
	# Une pelle de boulanger appuyée contre le flanc du four.
	_box(oven, "Peel", Vector3(0.08, 2.0, 0.04), Vector3(1.15, 1.0, 0.5), WOOD)
	_box(oven, "PeelBlade", Vector3(0.45, 0.4, 0.04), Vector3(1.15, 2.1, 0.5), WOOD_LIGHT)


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
	_box(counter, "Top", Vector3(3.2, 0.12, 1.1), Vector3(0, 1.06, 0), COUNTER_TOP)
	# Une corbeille de baguettes, des boules, une tourte : le pain sur le comptoir.
	_box(counter, "Basket", Vector3(1.0, 0.3, 0.5), Vector3(-1.0, 1.27, 0), WOOD_DARK)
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
		_cylinder(sacks, "SackNeck%d" % i, 0.08, 0.16, 0.22, spots[i] + Vector3(0, 0.5, 0), FLOUR_NECK)
		# Une bande colorée sur le sac (sans lettre).
		_box(sacks, "SackBand%d" % i, Vector3(0.7, 0.14, 0.4), spots[i] + Vector3(0, 0.02, 0.2), SACK_BAND)


## Un peu de farine qui flotte, seulement près du four.
func _build_flour_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.name = "FlourDust"
	dust.amount = FLOUR_DUST_AMOUNT
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.local_coords = true
	dust.position = Vector3(-4.6, 1.8, -1.6)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.0, 1.0, 0.6)
	dust.direction = Vector3(0, -1, 0)
	dust.spread = 25.0
	dust.initial_velocity_min = 0.03
	dust.initial_velocity_max = 0.12
	dust.gravity = Vector3(0, -0.02, 0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	var mote := SphereMesh.new()
	mote.radius = 0.02
	mote.height = 0.04
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(FLOUR_DUST_COLOR, FLOUR_DUST_ALPHA)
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


func _box(parent: Node, piece_name: String, size: Vector3, at: Vector3, look: Dictionary) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent, piece_name, mesh, at, look)


func _cylinder(parent: Node, piece_name: String, top: float, bottom: float, height: float, at: Vector3, look: Dictionary) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return _piece(parent, piece_name, mesh, at, look)


func _sphere(parent: Node, piece_name: String, radius: float, look: Dictionary) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _piece(parent, piece_name, mesh, Vector3.ZERO, look)


func _piece(parent: Node, piece_name: String, mesh: Mesh, at: Vector3, look: Dictionary) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.position = at
	parent.add_child(piece)
	_paint(piece, look["kind"] as StringName, look["painting"] as Texture2D)
	var material: ShaderMaterial = piece.material_override as ShaderMaterial
	material.set_shader_parameter(&"tint", look["tint"])
	material.set_shader_parameter(&"desaturate", look.get("desaturate", 0.0))
	return piece
