class_name FoliageSway
extends Node3D
## Vent dans le feuillage (#174) : pièce réutilisable, indépendante de la place du village.
##
## Poser le balancement sur n'importe quel arbre, de deux façons :
## - par script : `FoliageSway.new()` ajouté à l'arbre, avec `targets = [mesh_a, mesh_b]` (les blobs
##   de feuillage) ; vide, tous les `MeshInstance3D` du parent de ce nœud et leurs descendants ;
## - par matériau : `FoliageSway.make_material(couleur)` rend un `ShaderMaterial`
##   (shaders/foliage_sway.gdshader) à mettre en `material_override` ; il faut alors y écrire
##   `sway_time`. Le tronc n'a pas besoin de ce matériau.
## Chaque maillage reste ancré par son bas et se balance par son haut (`anchor_y`, `reach` : calculés
## depuis la boîte du maillage si `auto_reach`). La couleur du matériau existant du maillage est
## gardée. Le temps est celui du nœud (`time`) : `auto_advance = false` + `advance(delta)` pour
## le piloter à la main (aperçus et tests reproductibles).

const SHADER: Shader = preload("res://shaders/foliage_sway.gdshader")

@export var targets: Array[MeshInstance3D] = []
@export var strength: float = 0.12
@export var flutter: float = 0.03
@export var speed: float = 1.2
@export var wind_direction: Vector2 = Vector2(1.0, 0.3)
@export var auto_reach: bool = true
@export var auto_advance: bool = true

var time: float = 0.0
var materials: Array[ShaderMaterial] = []


static func make_material(color: Color = Palette.LINDEN) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("albedo", color)
	return mat


func _ready() -> void:
	var meshes: Array[MeshInstance3D] = []
	meshes.append_array(targets)
	if meshes.is_empty() and get_parent() != null:
		_collect(get_parent(), meshes)
	for mesh: MeshInstance3D in meshes:
		apply_to(mesh)


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func apply_to(mesh: MeshInstance3D) -> ShaderMaterial:
	var color: Color = Palette.LINDEN
	var existing: Material = mesh.material_override
	if existing == null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
		existing = mesh.get_surface_override_material(0)
		if existing == null:
			existing = mesh.mesh.surface_get_material(0)
	if existing is StandardMaterial3D:
		color = (existing as StandardMaterial3D).albedo_color
	# Un feuillage en face peinte (PaintedFace) ou en aquarelle du kit (KitPainter) garde sa peinture : le vent
	# se règle sur son matériau (chaque maillage a le sien : l'ancrage et la portée sont ceux du maillage).
	var painted: ShaderMaterial = existing as ShaderMaterial
	var is_painted: bool = painted != null and (painted.shader == PaintedFace.SHADER or painted.shader == KitPainter.SHADER)
	var mat: ShaderMaterial = painted if is_painted else make_material(color)
	# Un modèle texturé (l'arbre du kit, #224) garde sa texture : la couleur multiplie, blanche.
	var textured: StandardMaterial3D = existing as StandardMaterial3D
	if not is_painted and textured != null and textured.albedo_texture != null:
		mat.set_shader_parameter("albedo_texture", textured.albedo_texture)
		mat.set_shader_parameter("use_texture", true)
		mat.set_shader_parameter("albedo", Color.WHITE)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("flutter", flutter)
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("wind_direction", wind_direction)
	if auto_reach and mesh.mesh != null:
		var box: AABB = mesh.mesh.get_aabb()
		mat.set_shader_parameter("anchor_y", box.position.y)
		mat.set_shader_parameter("reach", maxf(box.size.y, 0.01))
	mat.set_shader_parameter("sway_time", time)
	if not is_painted:
		mesh.material_override = mat
	materials.append(mat)
	return mat


func advance(delta: float) -> void:
	time += delta
	for mat: ShaderMaterial in materials:
		mat.set_shader_parameter("sway_time", time)


func _collect(node: Node, into: Array[MeshInstance3D]) -> void:
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			into.append(child as MeshInstance3D)
		_collect(child, into)
