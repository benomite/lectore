class_name KitPainter
extends RefCounted
## Peint un modèle du kit Kenney Fantasy Town (#222) à l'aquarelle : `KitPainter.paint(modèle)` parcourt
## le modèle instancié et remplace ses matériaux (une palette plate) par un matériau `kit_watercolor` choisi
## selon la famille de surface (mur de pierre, mur de bois, toit, sol, bois, feuillage, métal, eau).
## Les peintures sont celles de Gemini (assets/art/faces/). Aucun texte dans ces images (invariant n°4) ;
## les étiquettes ne passent jamais par ce matériau (invariant n°3).

const SHADER: Shader = preload("res://shaders/kit_watercolor.gdshader")
const PALETTE: Texture2D = preload("res://assets/models/kenney_fantasy_town/Textures/colormap.png")

const STONE_WALL: StringName = &"stone_wall"
const WOOD_WALL: StringName = &"wood_wall"
const ROOF: StringName = &"roof"
const GROUND: StringName = &"ground"
const WOOD_PROPS: StringName = &"wood_props"
const FOLIAGE: StringName = &"foliage"
const METAL: StringName = &"metal"
const WATER: StringName = &"water"
const CLOTH: StringName = &"cloth"
const LAMP_POST: StringName = &"lamp_post"
const BENCH: StringName = &"bench"

## La lumière des maisons du kit (#254) : celle des bâtiments héros (`PAINTED_IN_UV`), marches fondues,
## lumière qui tourne autour du volume, ombre portée qui voile sans trancher, plus un léger lavis.
const SOFT_BUILDING_LIGHT: Dictionary = {"step_softness": 0.35, "light_wrap": 0.3, "shadow_weight": 0.6, "wash": 0.1}

## Par famille : la peinture, son échelle en mètres, la teinte, et les réglages propres (lumière, palette).
const FAMILIES: Dictionary = {
	STONE_WALL: {"texture": "res://assets/art/faces/wall_stone_v1.png", "tile_size": 2.5, "tint": Color(1.0, 1.0, 1.0), "palette_mix": 0.15, "light": SOFT_BUILDING_LIGHT},
	WOOD_WALL: {"texture": "res://assets/art/faces/wall_wood_v1.png", "tile_size": 2.5, "tint": Color(1.0, 1.0, 1.0), "palette_mix": 0.15, "light": SOFT_BUILDING_LIGHT},
	ROOF: {"texture": "res://assets/art/faces/roof_tiles_v1.png", "tile_size": 2.4, "tint": Color(1.0, 1.0, 1.0), "palette_mix": 0.15, "light": SOFT_BUILDING_LIGHT},
	GROUND: {"texture": "res://assets/art/faces/ground_path_v1.png", "tile_size": 2.4, "tint": Color(1.0, 1.0, 1.0)},
	# Le bois du mobilier laisse passer un peu plus de la palette du kit : l'auvent rouge d'un étal reste rouge.
	WOOD_PROPS: {"texture": "res://assets/art/faces/wall_wood_v1.png", "tile_size": 1.5, "tint": Color(0.9, 0.82, 0.74), "palette_mix": 0.4, "light": SOFT_BUILDING_LIGHT},
	# Une bannière : un lavis d'enduit dont la couleur (rouge, verte) vient surtout de la palette du kit.
	CLOTH: {"texture": "res://assets/art/faces/wall_plaster_v1.png", "tile_size": 1.0, "tint": Color(1.0, 1.0, 1.0), "palette_mix": 0.9, "light": SOFT_BUILDING_LIGHT},
	FOLIAGE: {
		"texture": "res://assets/art/faces/foliage_green_v1.png",
		"tile_size": 2.0,
		"tint": Color(1.0, 1.0, 1.0),
		"palette_mix": 0.2,
		"light": {"step_softness": 0.5, "light_wrap": 0.6, "shadow_weight": 0.35, "blend_sharpness": 3.0},
	},
	LAMP_POST: {"texture": "res://assets/art/faces/wall_plaster_v1.png", "tile_size": 1.0, "tint": Palette.RIVER_BLUE, "palette_mix": 0.2},
	BENCH: {"texture": "res://assets/art/faces/wall_wood_v1.png", "tile_size": 1.5, "tint": Palette.TERRACOTTA, "palette_mix": 0.0},
	METAL: {"texture": "res://assets/art/faces/roof_slate_v1.png", "tile_size": 1.0, "tint": Color(0.85, 0.88, 1.0), "palette_mix": 0.2, "light": SOFT_BUILDING_LIGHT},
	WATER: {
		"texture": "res://assets/art/faces/wall_plaster_v1.png",
		"tile_size": 3.0,
		"tint": Color(0.7, 0.85, 1.0),
		"palette_mix": 0.2,
		"light": {"step_softness": 0.5, "shadow_weight": 0.3},
	},
}
const PAINTED_IN_UV: Dictionary = {
	"tile_size": 1.0,
	"tint": Color(1.0, 1.0, 1.0),
	"palette_mix": 0.0,
	"light": {"step_softness": 0.35, "light_wrap": 0.3, "shadow_weight": 0.6},
}

## Famille d'un modèle selon son nom : les règles sont testées dans l'ordre, la première dont un préfixe
## convient gagne. Chaque règle : [famille, préfixes].
const RULES: Array = [
	[FOLIAGE, ["tree", "hedge"]],
	[ROOF, ["roof"]],
	[CLOTH, ["banner"]],
	[GROUND, ["road"]],
	[WOOD_WALL, ["wall-wood"]],
	[BENCH, ["stall-bench"]],
	[WOOD_PROPS, ["planks", "poles", "pillar-wood", "stairs-wood", "stairs-wide-wood", "stall", "cart", "fence", "balcony", "overhang", "wheel","windmill", "watermill"]],
	[LAMP_POST, ["lantern"]],
	[METAL, ["blade"]],
	[STONE_WALL, ["wall", "pillar-stone", "stairs", "fountain", "chimney", "rock"]],
]


## La famille d'un modèle du kit, d'après son nom (`wall-wood-door`, `wall-wood-door.glb` ou un chemin).
## Un nom inconnu se peint comme un mur de pierre.
static func family_for(model_name: String) -> StringName:
	var base: String = model_name
	if model_name.contains(".") or model_name.contains("/"):
		base = model_name.get_file().get_basename()
	base = base.to_lower()
	for rule: Array in RULES:
		for prefix: String in rule[1]:
			if base.begins_with(prefix):
				return rule[0]
	return STONE_WALL


## Un matériau neuf pour cette famille.
static func material(family: StringName) -> ShaderMaterial:
	assert(FAMILIES.has(family), "famille de surface inconnue : %s" % family)
	var spec: Dictionary = FAMILIES[family]
	return _material(load(spec["texture"] as String) as Texture2D, spec)


static func painted_in_uv(painting: Texture2D) -> ShaderMaterial:
	var mat: ShaderMaterial = _material(painting, PAINTED_IN_UV)
	mat.set_shader_parameter(&"painted_in_uv", true)
	return mat


static func _material(painting: Texture2D, spec: Dictionary) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"painting", painting)
	mat.set_shader_parameter(&"kit_palette", PALETTE)
	mat.set_shader_parameter(&"tile_size", spec["tile_size"])
	mat.set_shader_parameter(&"tint", spec["tint"])
	if spec.has("palette_mix"):
		mat.set_shader_parameter(&"palette_mix", spec["palette_mix"])
	var light: Dictionary = spec.get("light", {})
	for param: String in light:
		mat.set_shader_parameter(StringName(param), light[param])
	return mat


## Peint tout le modèle : chaque surface reçoit le matériau de la famille du modèle (`family` la force si
## elle est donnée) ; une surface dont le matériau d'origine s'appelle « Water » reçoit celui de l'eau.
## Rend le nombre de surfaces peintes.
static func paint(model: Node, family: StringName = &"") -> int:
	var fam: StringName = family
	if fam == &"":
		var source: String = model.scene_file_path if model.scene_file_path != "" else String(model.name)
		fam = family_for(source)
	var painted: int = 0
	for node: Node in _mesh_nodes(model):
		var mi: MeshInstance3D = node as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var original: Material = mi.mesh.surface_get_material(i)
			var surface_family: StringName = WATER if original != null and original.resource_name == "Water" else fam
			mi.set_surface_override_material(i, material(surface_family))
			painted += 1
	return painted


## Rend ses matériaux d'origine au modèle.
static func unpaint(model: Node) -> void:
	for node: Node in _mesh_nodes(model):
		var mi: MeshInstance3D = node as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, null)


static func _mesh_nodes(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			found.append(n)
		stack.append_array(n.get_children())
	return found


static func dye(painted: Node3D, color: Color, amount: float) -> void:
	for node: Node in painted.find_children("*", "MeshInstance3D", true, false):
		var piece: MeshInstance3D = node as MeshInstance3D
		for surface: int in piece.mesh.get_surface_count():
			var dyed: ShaderMaterial = piece.get_active_material(surface).duplicate() as ShaderMaterial
			dyed.set_shader_parameter(&"wash_color", color)
			dyed.set_shader_parameter(&"wash", amount)
			piece.set_surface_override_material(surface, dyed)
