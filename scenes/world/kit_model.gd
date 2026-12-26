class_name KitModel
extends RefCounted
## Les modèles du Fantasy Town Kit 2.0 de Kenney (CC0, #212) posés dans le monde : un modèle par nom de
## fichier de `assets/models/kenney_fantasy_town/`, à l'échelle et au cap voulus. Tous les modèles du kit
## ont leur pied à y = 0 ; leur origine est au centre de leur case d'un mètre.

const FOLDER: String = "res://assets/models/kenney_fantasy_town/"
## Le repère posé sur la racine d'un modèle du kit : il garde la texture du kit (sa couleur est dans le modèle),
## il n'est pas repeint en face peinte.
const META: StringName = &"kit_model"


## Vrai si `node` est un modèle du kit ou en descend.
static func is_part_of_kit_model(node: Node) -> bool:
	var current: Node = node
	while current != null:
		if current.has_meta(META):
			return true
		current = current.get_parent()
	return false


## Le modèle `model_name` (sans `.glb`), posé en `at`, tourné de `yaw` radians, agrandi de `scale`.
static func place(model_name: String, at: Vector3, yaw: float = 0.0, scale: float = 1.0) -> Node3D:
	var scene: PackedScene = load("%s%s.glb" % [FOLDER, model_name]) as PackedScene
	assert(scene != null, "KitModel : le modèle %s n'existe pas dans le kit" % model_name)
	var model: Node3D = scene.instantiate() as Node3D
	model.name = model_name.to_pascal_case()
	model.set_meta(META, true)
	model.position = at
	model.rotation.y = yaw
	model.scale = Vector3.ONE * scale
	return model


## Tous les maillages d'un modèle.
static func meshes(model: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		found.append(node as MeshInstance3D)
	return found
