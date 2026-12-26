class_name DriftingLeaves
extends Node3D
## Quelques feuilles qui tombent en dérivant dans le vent (#174) : pièce réutilisable, indépendante
## de la place. Un seul `MultiMeshInstance3D` (un appel de dessin), la position de chaque feuille est
## une fonction pure du temps (`leaf_position`) : pas de physique, pas d'état, reproductible.
## Poser le nœud dans n'importe quelle scène 3D : les feuilles vivent dans la boîte `area`
## (centrée sur le nœud ; la feuille ressort en haut quand elle atteint le bas). `auto_advance =
## false` + `advance(delta)` pour piloter le temps à la main.

@export var count: int = 14
@export var area: Vector3 = Vector3(8.0, 3.0, 6.0)
@export var wind: Vector2 = Vector2(0.7, 0.2)
@export var fall_speed: float = 0.22
@export var leaf_size: Vector2 = Vector2(0.14, 0.09)
@export var auto_advance: bool = true

var time: float = 0.0
var multimesh: MultiMesh


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = leaf_size
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = count
	var colors: Array[Color] = [Palette.LINDEN, Palette.OCHRE, Palette.TERRACOTTA]
	for i: int in count:
		multimesh.set_instance_color(i, colors[i % colors.size()])
	var holder := MultiMeshInstance3D.new()
	holder.name = "Leaves"
	holder.multimesh = multimesh
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holder)
	_place()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(delta: float) -> void:
	time += delta
	_place()


## Position locale de la feuille `i` à l'instant `t` : tombe, glisse avec le vent, ondule.
func leaf_position(i: int, t: float) -> Vector3:
	var r0: float = _rand(i, 1.0)
	var r1: float = _rand(i, 2.0)
	var r2: float = _rand(i, 3.0)
	var r3: float = _rand(i, 4.0)
	var cycle: float = fposmod(t * fall_speed * (0.7 + 0.6 * r3) / maxf(area.y, 0.01) + r2, 1.0)
	var y: float = area.y * (0.5 - cycle)
	var x: float = fposmod(r0 * area.x + t * wind.x * (0.6 + 0.8 * r3), area.x) - area.x * 0.5
	var z: float = fposmod(r1 * area.z + t * wind.y * (0.6 + 0.8 * r3), area.z) - area.z * 0.5
	x += sin(t * 1.7 + r0 * TAU) * 0.25
	z += cos(t * 1.3 + r1 * TAU) * 0.15
	return Vector3(x, y, z)


func _place() -> void:
	if multimesh == null:
		return
	for i: int in count:
		var spin: float = time * (0.8 + _rand(i, 5.0)) + _rand(i, 6.0) * TAU
		var basis := Basis.from_euler(Vector3(spin * 0.7, spin, spin * 0.4))
		multimesh.set_instance_transform(i, Transform3D(basis, leaf_position(i, time)))


static func _rand(i: int, k: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + k * 78.233) * 43758.5453, 1.0)
