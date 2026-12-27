class_name PaintedSprite
extends MeshInstance3D
## Une image aquarelle posée dans le monde : un morceau d'une feuille (personnage, boîte aux lettres,
## colis…), papier détaché (shader `painted_cutout`), toujours tourné vers la caméra. Aucune lettre dans
## l'image (invariant n°4).

@export var painting: Texture2D:
	set(value):
		painting = value
		_refresh()
## Le morceau de la feuille, en UV (0..1).
@export var region: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0):
	set(value):
		region = value
		_refresh()
## Taille dans le monde, en mètres.
@export var size: Vector2 = Vector2(1.0, 1.0):
	set(value):
		size = value
		_refresh()
## Où les pieds (le bas de l'objet) touchent le sol, de 0 (haut du morceau) à 1 (bas).
@export_range(0.0, 1.0) var ground: float = 1.0:
	set(value):
		ground = value
		_refresh()
@export var flip_h: bool = false:
	set(value):
		flip_h = value
		_refresh()
## Penche l'image dans le plan de l'écran, en radians (une tête qui se penche).
@export var roll: float = 0.0

var _material: ShaderMaterial


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_refresh()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		global_rotation = Vector3(0.0, camera.global_rotation.y, 0.0)
		rotate_object_local(Vector3.BACK, roll)


func _refresh() -> void:
	if not is_node_ready():
		return
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/painted_cutout.gdshader") as Shader
		var quad: QuadMesh = QuadMesh.new()
		quad.material = _material
		mesh = quad
	(mesh as QuadMesh).size = size
	position.y = size.y * (ground - 0.5)
	_material.set_shader_parameter(&"painting", painting)
	_material.set_shader_parameter(&"uv_rect", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
	_material.set_shader_parameter(&"flip_h", flip_h)
