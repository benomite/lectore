class_name Building
extends StaticBody3D
## Un bâtiment du village : volume (porte les ombres et bloque le facteur ; dessiné en faces peintes si
## `painted_volume`, sinon jamais) et façade peinte (ADR 0002). `Door` marque l'endroit où le facteur se présente pour livrer.

## L'aquarelle de la façade, générée sur fond papier (sans lettres, invariant n°4).
@export var painting: Texture2D:
	set(value):
		painting = value
		_paint()

## Vrai une fois la lanterne de croissance allumée (data/village_growth.json, étapes `light`).
var lit: bool = false

const LANTERN_POSITION: Vector3 = Vector3(1.05, 1.85, 0.2)
const LANTERN_COLOR: Color = Color(1.0, 0.78, 0.38)
const DOOR_STANDOFF: float = 1.0


## Vrai : les murs et le toit sont dessinés avec des faces peintes (shader `painted_face`) ; faux : ils
## ne font que porter les ombres, seule la façade se voit.
@export var painted_volume: bool = false:
	set(value):
		painted_volume = value
		_paint_volume()
## Peintures des murs et du toit ; vide = la peinture de remplacement de `PaintedFace`.
@export var wall_painting: Texture2D:
	set(value):
		wall_painting = value
		_paint_volume()
@export var roof_painting: Texture2D:
	set(value):
		roof_painting = value
		_paint_volume()


func _ready() -> void:
	_paint()
	_paint_volume()


func door() -> Marker3D:
	return $Door as Marker3D


func facade_half_width() -> float:
	return ((get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size.x * 0.5 * scale.x


## Vrai si une étape `light` débloquée vise ce bâtiment (son nom de nœud).
func is_lit_by(unlocked_ids: Array, steps: Array) -> bool:
	for step: Variant in steps:
		if not step is Dictionary:
			continue
		var s: Dictionary = step
		if str(s.get("kind", "")) == "light" and str(s.get("target", "")) == str(name) and unlocked_ids.has(str(s.get("id", ""))):
			return true
	return false


## Allume la lanterne si les ids donnés (#190) la débloquent ; sans effet sinon : une lanterne
## allumée ne s'éteint jamais, la croissance du village ne fait que s'ajouter.
func show_growth(unlocked_ids: Array, steps: Array) -> void:
	if lit or not is_lit_by(unlocked_ids, steps):
		return
	lit = true
	add_child(_make_lantern())


## Une lanterne chaude près de la porte : halo doux, flamme, lumière. Aucun texte (invariant n°4).
func _make_lantern() -> Node3D:
	var root := Node3D.new()
	root.name = "Lantern"
	root.position = LANTERN_POSITION
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 128
	glow.height = 128
	var gradient := Gradient.new()
	gradient.set_color(0, Color(LANTERN_COLOR, 0.85))
	gradient.set_color(1, Color(LANTERN_COLOR, 0.0))
	glow.gradient = gradient
	var halo_material := StandardMaterial3D.new()
	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_material.albedo_texture = glow
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	halo.mesh = quad
	halo.material_override = halo_material
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	var flame_material := StandardMaterial3D.new()
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_material.albedo_color = LANTERN_COLOR.lerp(Color.WHITE, 0.3)
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	var sphere := SphereMesh.new()
	sphere.radius = 0.13
	sphere.height = 0.26
	flame.mesh = sphere
	flame.material_override = flame_material
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flame)
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = LANTERN_COLOR
	lamp.light_energy = 0.8
	lamp.omni_range = 4.0
	lamp.shadow_enabled = false
	root.add_child(lamp)
	return root


## Chaque instance a son propre matériau : la peinture d'un bâtiment ne déteint pas sur les autres.
func _paint() -> void:
	if not is_node_ready() or painting == null:
		return
	var facade: ShaderMaterial = ($Facade as MeshInstance3D).get_surface_override_material(0).duplicate()
	facade.set_shader_parameter(&"painting", painting)
	($Facade as MeshInstance3D).set_surface_override_material(0, facade)


## Le volume : peint (ombres comprises) ou invisible (ombres seules, comme avant). Chaque instance a ses
## propres matériaux.
func _paint_volume() -> void:
	if not is_node_ready():
		return
	var walls: MeshInstance3D = $Walls as MeshInstance3D
	var roof: MeshInstance3D = $Roof as MeshInstance3D
	if painted_volume:
		walls.set_surface_override_material(0, PaintedFace.material(PaintedFace.WALL, wall_painting))
		roof.set_surface_override_material(0, PaintedFace.material(PaintedFace.ROOF, roof_painting))
		walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		walls.set_surface_override_material(0, null)
		roof.set_surface_override_material(0, null)
		walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
