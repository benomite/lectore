class_name PartyDecor
extends Node3D
## La place décorée pour la fête de fin de semaine : une guirlande peinte entre chaque paire de lampadaires
## voisins, une lanterne ronde accrochée à chaque lampadaire, et les invités rassemblés devant le bureau de
## poste. Aucun texte dans les images (invariant n°4).

const GARLAND: Texture2D = preload("res://assets/art/objets/fete_guirlande_v1.png")
const LANTERN: PackedScene = preload("res://assets/models/meshy/mobilier/lanterne_fete.glb")
const GARLAND_HEIGHT: float = 3.2
const LANTERN_HEIGHT: float = 2.0
const LANTERN_SIZE: float = 0.75
const LANTERN_REACH: float = 0.5
const LANTERN_LIGHT_COLOR: Color = Color(1.0, 0.82, 0.55)
const LANTERN_LIGHT_ENERGY: float = 0.7
const LANTERN_LIGHT_RANGE: float = 3.5
const GUESTS_CENTER: Vector2 = Vector2(0.0, -4.4)
const GUESTS_SPREAD: float = 4.2
const GUESTS_ARC_DEPTH: float = 0.35

var garlands: Array[Node3D] = []
var lanterns: Array[Node3D] = []


## Les lampadaires de la place, du plus à l'ouest au plus à l'est : deux voisins portent une guirlande.
static func lamp_posts() -> Array[Vector3]:
	var posts: Array[Vector3] = []
	posts.assign(SquareScenery.LANTERN_SPOTS)
	posts.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	return posts


## Où se tient chaque invité : en demi-cercle devant le bureau de poste, les extrémités un peu en retrait.
static func guest_spots(count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in count:
		var across: float = (float(i) + 0.5) / float(count) * 2.0 - 1.0
		out.append(Vector3(GUESTS_CENTER.x + across * GUESTS_SPREAD, 0.0, GUESTS_CENTER.y - (1.0 - across * across) * GUESTS_ARC_DEPTH))
	return out


func _ready() -> void:
	var posts: Array[Vector3] = lamp_posts()
	for i: int in posts.size():
		if i + 1 < posts.size():
			_hang_garland(posts[i], posts[i + 1], i)
		lanterns.append(_hang_lantern(posts[i], i))


func _hang_garland(from: Vector3, to: Vector3, index: int) -> void:
	var strip: MeshInstance3D = MeshInstance3D.new()
	strip.name = "Garland%d" % index
	strip.mesh = PaintedGroup.card(GARLAND, from.distance_to(to) * GARLAND.get_height() / GARLAND.get_width())
	strip.position = (from + to) / 2.0 + Vector3.UP * (GARLAND_HEIGHT - (strip.mesh as QuadMesh).size.y)
	strip.rotation.y = -Vector2(to.x - from.x, to.z - from.z).angle()
	add_child(strip)
	garlands.append(strip)


func _hang_lantern(post: Vector3, index: int) -> Node3D:
	var lantern: PaintedModel = PaintedModel.of(LANTERN, LANTERN_SIZE)
	lantern.name = "PartyLantern%d" % index
	lantern.position = post + Vector3(LANTERN_REACH, LANTERN_HEIGHT, 0.0)
	add_child(lantern)
	for mesh: MeshInstance3D in KitModel.meshes(lantern):
		PaintedGroup.wash_out_near_the_camera(mesh.get_active_material(0) as ShaderMaterial)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "Light"
	light.light_color = LANTERN_LIGHT_COLOR
	light.light_energy = LANTERN_LIGHT_ENERGY
	light.omni_range = LANTERN_LIGHT_RANGE
	light.shadow_enabled = false
	lantern.add_child(light)
	return lantern
