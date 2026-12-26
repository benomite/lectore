class_name GroundPatch
extends MeshInstance3D
## Une tache peinte posée à plat sur le sol du village (rivière, pont). Un objet de la place (banc, bac,
## carré de légumes) n'est jamais une tache plate : il a son volume (#199).
## Même aquarelle détachée que les façades (shader `painted_cutout`) : jamais un aplat de couleur,
## jamais de lettres (invariant n°4). `tint` teinte la peinture ; `size` est (largeur x, profondeur z).

@export var painting: Texture2D
@export var size: Vector2 = Vector2(1.0, 1.0)
@export var tint: Color = Color.WHITE


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/painted_cutout.gdshader") as Shader
	material.set_shader_parameter(&"painting", painting)
	material.set_shader_parameter(&"tint", tint)
	var quad := QuadMesh.new()
	quad.size = size
	quad.orientation = PlaneMesh.FACE_Y
	quad.material = material
	mesh = quad
