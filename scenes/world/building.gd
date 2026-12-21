class_name Building
extends StaticBody3D
## Un bâtiment du village : volume (porte les ombres et bloque le facteur), toit, façade peinte
## (ADR 0002). `Door` marque l'endroit où le facteur se présente pour livrer.

@export var wall_color: Color = Color(0.913725, 0.72549, 0.431373):
	set(value):
		wall_color = value
		_paint()
@export var roof_color: Color = Color(0.85098, 0.509804, 0.419608):
	set(value):
		roof_color = value
		_paint()
@export var facade_tint: Color = Color.WHITE:
	set(value):
		facade_tint = value
		_paint()


func _ready() -> void:
	_paint()


func door() -> Marker3D:
	return $Door as Marker3D


## Chaque instance a ses propres matériaux : les couleurs d'un bâtiment ne déteignent pas sur les autres.
func _paint() -> void:
	if not is_node_ready():
		return
	var walls: StandardMaterial3D = ($Walls as MeshInstance3D).get_surface_override_material(0).duplicate()
	walls.albedo_color = wall_color
	($Walls as MeshInstance3D).set_surface_override_material(0, walls)
	var roof: StandardMaterial3D = ($Roof as MeshInstance3D).get_surface_override_material(0).duplicate()
	roof.albedo_color = roof_color
	($Roof as MeshInstance3D).set_surface_override_material(0, roof)
	var facade: ShaderMaterial = ($Facade as MeshInstance3D).get_surface_override_material(0).duplicate()
	facade.set_shader_parameter(&"tint", facade_tint)
	($Facade as MeshInstance3D).set_surface_override_material(0, facade)
