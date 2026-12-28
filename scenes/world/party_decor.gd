class_name PartyDecor
extends Node3D
## La place décorée pour la fête de fin de semaine : une guirlande peinte entre chaque paire de lampadaires
## voisins, une lanterne peinte accrochée à chaque lampadaire, et les invités rassemblés devant le bureau de
## poste. Les peintures sont celles de la seconde (`assets/art/objets/fete_*`) ; sans peinture, la place reste
## nue à cet endroit plutôt que de montrer une forme plate. Aucun texte dans les images (invariant n°4).

const GARLAND_PATH: String = "res://assets/art/objets/fete_guirlande_v1.png"
const LANTERN_PATH: String = "res://assets/art/objets/fete_lanterne_v1.png"
const GARLAND_HEIGHT: float = 3.2
const GARLAND_DROP: float = 0.8
const LANTERN_HEIGHT: float = 2.5
const LANTERN_SIZE: Vector2 = Vector2(0.55, 0.85)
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
	var painting: Texture2D = _painting(GARLAND_PATH)
	if painting == null:
		return
	var strip := PaintedSprite.new()
	strip.name = "Garland%d" % index
	add_child(strip)
	strip.painting = painting
	strip.size = Vector2(absf(to.x - from.x), GARLAND_DROP)
	strip.ground = 0.0
	strip.position = Vector3((from.x + to.x) / 2.0, GARLAND_HEIGHT, (from.z + to.z) / 2.0)
	garlands.append(strip)


func _hang_lantern(post: Vector3, index: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "PartyLantern%d" % index
	holder.position = Vector3(post.x, LANTERN_HEIGHT, post.z)
	add_child(holder)
	var painting: Texture2D = _painting(LANTERN_PATH)
	if painting != null:
		var sprite := PaintedSprite.new()
		sprite.name = "Painting"
		holder.add_child(sprite)
		sprite.painting = painting
		sprite.size = LANTERN_SIZE
		sprite.ground = 0.5
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = LANTERN_LIGHT_COLOR
	light.light_energy = LANTERN_LIGHT_ENERGY
	light.omni_range = LANTERN_LIGHT_RANGE
	light.shadow_enabled = false
	holder.add_child(light)
	return holder


func _painting(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
