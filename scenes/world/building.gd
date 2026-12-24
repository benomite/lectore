class_name Building
extends StaticBody3D
## Un bâtiment du village : volume (porte les ombres et bloque le facteur ; dessiné en faces peintes si
## `painted_volume`, sinon jamais) et façade peinte (ADR 0002). `Door` marque l'endroit où le facteur se présente pour livrer.

## L'aquarelle de la façade, générée sur fond papier (sans lettres, invariant n°4).
@export var painting: Texture2D:
	set(value):
		painting = value
		_paint()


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
