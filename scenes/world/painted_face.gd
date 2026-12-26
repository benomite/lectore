class_name PaintedFace
extends RefCounted
## Matériau « face peinte » (direction B, ADR 0002) : une aquarelle par sorte de face, posée sur des
## volumes simples (boîte, prisme, blob) par le shader `painted_face` (triplanaire en espace monde,
## lumière en paliers, ombres bleu-violet). La liste des textures que le second peint pour la place
## est dans docs/07-pipeline-assets-voix.md.

const SHADER: Shader = preload("res://shaders/painted_face.gdshader")

const WALL: StringName = &"wall"
const ROOF: StringName = &"roof"
const GROUND: StringName = &"ground"
const FOLIAGE: StringName = &"foliage"

## Par sorte de face : la peinture par défaut (textures de Gemini, assets/art/faces/, #197), le côté de la peinture en mètres du monde, et la teinte qui distingue les sortes entre elles.
const KINDS: Dictionary = {
	WALL: {
		"texture": "res://assets/art/faces/wall_plaster_v1.png",
		"tile_size": 3.0,
		"tint": Color(1.0, 1.0, 1.0),
	},
	ROOF: {
		"texture": "res://assets/art/faces/roof_tiles_v1.png",
		"tile_size": 2.4,
		"tint": Color(1.0, 1.0, 1.0),
	},
	GROUND: {
		"texture": "res://assets/art/faces/ground_cobbles_v1.png",
		"tile_size": 4.0,
		"tint": Color(1.0, 1.0, 1.0),
	},
	FOLIAGE: {
		"texture": "res://assets/art/faces/foliage_green_v1.png",
		"tile_size": 2.0,
		"tint": Color(1.0, 1.0, 1.0),
		# Un feuillage rond se peint en douceur (#199) : paliers fondus l'un dans l'autre, lumière qui
		# tourne autour de la boule, ombre portée qui voile sans rayer, raccords de projection fondus.
		"light": {
			"step_softness": 0.5,
			"light_wrap": 0.6,
			"shadow_weight": 0.35,
			"blend_sharpness": 3.0,
		},
	},
}

## Le lavis du sol de la place (#199) : la peinture se dilue vers un papier chaud, pour un sol plus clair
## et plus calme que les maisons (les personnages se détachent dessus). Les pavés de Gemini sont gros et
## très contrastés : il faut les diluer fort pour qu'ils ne restent qu'une trace sous les personnages.
const GROUND_WASH: float = 0.85
const GROUND_WASH_COLOR: Color = Color(0.98, 0.95, 0.88)


## Un matériau neuf pour cette sorte de face. `painting` remplace la peinture de remplacement ;
## `tile_size` (mètres du monde par répétition) remplace la valeur de la sorte si elle est > 0.
static func material(kind: StringName, painting: Texture2D = null, tile_size: float = 0.0) -> ShaderMaterial:
	assert(KINDS.has(kind), "sorte de face inconnue : %s" % kind)
	var spec: Dictionary = KINDS[kind]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"painting", painting if painting != null else load(spec["texture"] as String))
	mat.set_shader_parameter(&"tile_size", tile_size if tile_size > 0.0 else spec["tile_size"])
	mat.set_shader_parameter(&"tint", spec["tint"])
	var light: Dictionary = spec.get("light", {})
	for param: String in light:
		mat.set_shader_parameter(StringName(param), light[param])
	return mat


## Le sol de la place, lavé (#199) : même peinture, diluée vers un papier chaud.
static func washed_ground(painting: Texture2D = null) -> ShaderMaterial:
	var mat: ShaderMaterial = material(GROUND, painting)
	mat.set_shader_parameter(&"wash", GROUND_WASH)
	mat.set_shader_parameter(&"wash_color", GROUND_WASH_COLOR)
	return mat
