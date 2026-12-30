extends Control
## Aperçu déterministe du village vu de la caméra (l'outil de capture rend cette scène) : le facteur est posé à
## `spot` (au sol, x et z) et la caméra, qui le suit, prend son plan de maquette vue d'en haut. Les scènes
## `village_view_*` montrent le village à plusieurs endroits, `village_walk_*` une courte marche de la poste à
## l'étang, étape après étape.

const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")

@export var spot: Vector2 = Vector2(0.0, -6.0)


func _ready() -> void:
	var village: Control = VILLAGE.instantiate() as Control
	add_child(village)
	var postman: Postman = village.get_node("WorldView/World/PostOfficeSquare/Postman") as Postman
	postman.controlled = false
	postman.global_position = VillageRelief.on_walkway(Vector3(spot.x, 0.0, spot.y))
