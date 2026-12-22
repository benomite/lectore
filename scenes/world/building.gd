class_name Building
extends StaticBody3D
## Un bâtiment du village : volume (porte les ombres et bloque le facteur, jamais dessiné) et façade
## peinte (ADR 0002). `Door` marque l'endroit où le facteur se présente pour livrer.

## L'aquarelle de la façade, générée sur fond papier (sans lettres, invariant n°4).
@export var painting: Texture2D:
	set(value):
		painting = value
		_paint()


func _ready() -> void:
	_paint()


func door() -> Marker3D:
	return $Door as Marker3D


## Chaque instance a son propre matériau : la peinture d'un bâtiment ne déteint pas sur les autres.
func _paint() -> void:
	if not is_node_ready() or painting == null:
		return
	var facade: ShaderMaterial = ($Facade as MeshInstance3D).get_surface_override_material(0).duplicate()
	facade.set_shader_parameter(&"painting", painting)
	($Facade as MeshInstance3D).set_surface_override_material(0, facade)
