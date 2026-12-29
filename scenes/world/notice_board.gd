class_name NoticeBoard
extends RefCounted
## Un panneau d'affichage du village (#211) : un fond de bois peint, cadré, sur deux poteaux plantés dans
## le sol, sous un petit auvent de tuiles. Le tableau des cartes postales et le tableau de la carte s'en
## servent : ils tiennent debout devant le bureau de poste au lieu de flotter en l'air. Tout en faces
## peintes (`PaintedFace`), sans texte (invariant n°4). Le repère du panneau est au pied, sur le sol.

## Hauteur du bas du panneau au-dessus du sol : la boîte aux lettres et le colis passent devant, dessous.
const BOTTOM: float = 1.15
const POST: float = 0.1
const DEPTH: float = 0.06
const FRAME: float = 0.06
## Le cadre avance un peu devant le fond : il borde le panneau, en relief.
const FRAME_FORWARD: float = 0.02
## Bois du panneau, bois sombre des poteaux et du cadre, tuiles de l'auvent (sur l'enduit de Gemini).
const WOOD: Color = Color(0.66, 0.5, 0.34)
const DARK_WOOD: Color = Color(0.5, 0.36, 0.25)
const ROOF: Color = Color(0.95, 0.72, 0.66)


## Un matériau peint (l'enduit de Gemini, multiplié par `tint`) : bois, papier, couleurs posées dessus.
static func paint(tint: Color) -> ShaderMaterial:
	var mat: ShaderMaterial = PaintedFace.material(PaintedFace.WALL)
	mat.set_shader_parameter(&"tint", tint)
	return mat


## Centre de la face avant d'un panneau de hauteur `panel_height`, dans le repère du panneau : c'est là
## que se pose ce qu'on y affiche (un peu en avant, de l'épaisseur de la pièce).
static func face_center(panel_height: float) -> Vector3:
	return Vector3(0.0, BOTTOM + panel_height * 0.5, DEPTH * 0.5)


## Pose sous `parent` un panneau de `panel` (largeur, hauteur) : deux poteaux du sol à l'auvent, le fond
## de bois, un cadre sombre et l'auvent. Rend le centre de la face avant (voir `face_center`).
static func build(parent: Node3D, panel: Vector2) -> Vector3:
	var center: Vector3 = face_center(panel.y)
	var top: float = BOTTOM + panel.y
	var post_height: float = top + 0.2
	for side: int in 2:
		var sign_x: float = -1.0 if side == 0 else 1.0
		var post: MeshInstance3D = part("Post%d" % side, Vector3(POST, post_height, POST), DARK_WOOD)
		post.position = Vector3(sign_x * (panel.x * 0.5 - POST * 0.5), post_height * 0.5, -DEPTH * 0.5 - POST * 0.5)
		parent.add_child(post)
	var backing: MeshInstance3D = part("Backing", Vector3(panel.x, panel.y, DEPTH), WOOD)
	backing.position = Vector3(0.0, center.y, 0.0)
	parent.add_child(backing)
	var frames: Array[Dictionary] = [
		{"name": "FrameTop", "size": Vector3(panel.x + FRAME, FRAME, FRAME), "at": Vector3(0.0, top, FRAME_FORWARD)},
		{"name": "FrameBottom", "size": Vector3(panel.x + FRAME, FRAME, FRAME), "at": Vector3(0.0, BOTTOM, FRAME_FORWARD)},
		{"name": "FrameLeft", "size": Vector3(FRAME, panel.y, FRAME), "at": Vector3(-panel.x * 0.5, center.y, FRAME_FORWARD)},
		{"name": "FrameRight", "size": Vector3(FRAME, panel.y, FRAME), "at": Vector3(panel.x * 0.5, center.y, FRAME_FORWARD)},
	]
	for spec: Dictionary in frames:
		var strip: MeshInstance3D = part(String(spec["name"]), spec["size"] as Vector3, DARK_WOOD)
		strip.position = spec["at"] as Vector3
		parent.add_child(strip)
	# L'auvent : un petit toit à deux pans, l'arête le long du panneau.
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(0.4, 0.22, panel.x + 0.3)
	var roof: MeshInstance3D = MeshInstance3D.new()
	roof.name = "Roof"
	roof.mesh = prism
	roof.set_surface_override_material(0, PaintedFace.material(PaintedFace.ROOF))
	(roof.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter(&"tint", ROOF)
	roof.basis = Basis(Vector3.UP, PI * 0.5)
	roof.position = Vector3(0.0, post_height + 0.11 - 0.05, -DEPTH * 0.5)
	parent.add_child(roof)
	Solids.furniture(parent, [Solids.box(Vector3(panel.x, panel.y + BOTTOM, POST * 2.0))])
	return center


## Une pièce peinte en forme de boîte (`size`), de couleur `tint`, posée au repère du parent.
static func part(part_name: String, size: Vector3, tint: Color) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = part_name
	piece.mesh = box
	piece.set_surface_override_material(0, paint(tint))
	return piece
