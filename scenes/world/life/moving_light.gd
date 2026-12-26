class_name MovingLight
extends Node3D
## Une lumière qui bouge doucement (#174) : pièce réutilisable, indépendante de la place.
## - dérive du soleil : la `sun` (un `DirectionalLight3D`, à assigner) tourne de quelques degrés
##   autour de sa direction de départ et son énergie respire un peu ; le soleil reste chaud, à
##   gauche (docs/03), il ne fait que glisser ;
## - ombres de nuages : un plan bleu-violet posé juste au-dessus du sol (`cloud_height`, taille
##   `cloud_area`, centré sur ce nœud) qui multiplie la couleur du sol (shaders/cloud_shadow.gdshader)
##   et glisse avec le vent. `clouds = false` pour n'avoir que la dérive du soleil.
## `auto_advance = false` + `advance(delta)` pour piloter le temps à la main.

const CLOUD_SHADER: Shader = preload("res://shaders/cloud_shadow.gdshader")

@export var sun: DirectionalLight3D
@export var drift_degrees: float = 5.0
@export var drift_period: float = 60.0
@export var energy_swing: float = 0.08
@export var clouds: bool = true
@export var cloud_area: Vector2 = Vector2(16.0, 12.0)
@export var cloud_height: float = 0.03
@export var cloud_strength: float = 0.4
@export var shadow_color: Color = Color("#5B5A9A")
@export var cloud_wind: Vector2 = Vector2(0.35, 0.12)
@export var auto_advance: bool = true

var time: float = 0.0
var cloud_material: ShaderMaterial
var _base_rotation: Vector3
var _base_energy: float = 1.0
var _bound: bool = false


func _ready() -> void:
	if clouds:
		var plane := PlaneMesh.new()
		plane.size = cloud_area
		cloud_material = ShaderMaterial.new()
		cloud_material.shader = CLOUD_SHADER
		cloud_material.set_shader_parameter("shadow_color", shadow_color)
		cloud_material.set_shader_parameter("strength", cloud_strength)
		cloud_material.set_shader_parameter("wind", cloud_wind)
		var holder := MeshInstance3D.new()
		holder.name = "CloudShadows"
		holder.mesh = plane
		holder.material_override = cloud_material
		holder.position = Vector3(0.0, cloud_height, 0.0)
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(holder)
	_apply()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(delta: float) -> void:
	time += delta
	_apply()


func _apply() -> void:
	if sun != null:
		if not _bound:
			_base_rotation = sun.rotation
			_base_energy = sun.light_energy
			_bound = true
		var phase: float = time * TAU / maxf(drift_period, 0.01)
		sun.rotation = _base_rotation + Vector3(0.0, deg_to_rad(drift_degrees) * sin(phase), 0.0)
		sun.light_energy = _base_energy * (1.0 + energy_swing * sin(phase * 1.7))
	if cloud_material != null:
		cloud_material.set_shader_parameter("cloud_time", time)
