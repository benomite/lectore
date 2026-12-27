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


## Le modèle `model_name` (sans `.glb`), posé en `at`, tourné de `yaw` radians, agrandi de `scale`, et peint
## à l'aquarelle du kit (`KitPainter`, #222) : jamais la palette plate du kit (#227).
static func place(model_name: String, at: Vector3, yaw: float = 0.0, scale: float = 1.0) -> Node3D:
	var scene: PackedScene = load("%s%s.glb" % [FOLDER, model_name]) as PackedScene
	assert(scene != null, "KitModel : le modèle %s n'existe pas dans le kit" % model_name)
	var model: Node3D = scene.instantiate() as Node3D
	model.name = model_name.to_pascal_case()
	model.set_meta(META, true)
	KitPainter.paint(model, KitPainter.family_for(model_name))
	model.position = at
	model.rotation.y = yaw
	model.scale = Vector3.ONE * scale
	return model


## Peint à l'aquarelle les modèles du kit posés dans une scène (`.tscn`) sous `root` et marqués `META` :
## ceux qui n'ont pas encore de matériau aquarelle (ceux de `place` et des maisons le sont déjà).
static func paint_scene_models(root: Node) -> void:
	for node: Node in root.get_children():
		if node.has_meta(META) and not KitModel.meshes(node).is_empty() and not is_watercolor(KitModel.meshes(node)[0]):
			KitPainter.paint(node)
		else:
			paint_scene_models(node)


## Vrai si ce maillage est peint à l'aquarelle du kit (la surface 0, ou le matériau qui la remplace).
static func is_watercolor(mesh: MeshInstance3D) -> bool:
	var material: Material = mesh.material_override
	if material == null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
		material = mesh.get_surface_override_material(0)
	return material is ShaderMaterial and (material as ShaderMaterial).shader == KitPainter.SHADER


## Tous les maillages d'un modèle.
static func meshes(model: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		found.append(node as MeshInstance3D)
	return found
