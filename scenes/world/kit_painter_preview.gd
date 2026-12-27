extends Node3D
## Aperçu du kit Kenney peint à l'aquarelle (#222) : au fond les modèles tels que le kit les livre (couleurs
## plates), devant les mêmes modèles peints par `KitPainter`. Mur à fenêtre et volets, toit, fontaine, arbre,
## chariot.

const DIR: String = "res://assets/models/kenney_fantasy_town/"
const MODELS: Array[String] = ["wall-window-shutters", "roof", "fountain-round", "tree", "cart"]
const SPACING: float = 3.6


func _ready() -> void:
	for i: int in MODELS.size():
		var x: float = (i - (MODELS.size() - 1) / 2.0) * SPACING
		_place(MODELS[i], Vector3(x, 0.0, -2.6), false)
		_place(MODELS[i], Vector3(x, 0.0, 1.4), true)


func _place(model_name: String, at: Vector3, painted: bool) -> void:
	var scene: PackedScene = load("%s%s.glb" % [DIR, model_name]) as PackedScene
	var model: Node3D = scene.instantiate() as Node3D
	model.name = ("Painted_%s" if painted else "Raw_%s") % model_name
	model.position = at
	model.scale = Vector3.ONE * 2.0
	add_child(model)
	if painted:
		KitPainter.paint(model)
