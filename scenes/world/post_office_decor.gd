class_name PostOfficeDecor
extends Node3D
## Les décorations gagnées, posées autour du bureau de poste (docs/01 « Décorer ») : le bureau se
## remplit à mesure des récompenses. À poser en enfant du bâtiment. Formes simples, sans texte.

## Récompenses de genre `decoration` connues du monde : id → { position locale, constructeur }.
## Une décoration gagnée sans forme ici n'est pas dessinée (le jeu continue).
const SPOTS: Dictionary = {
	"plante_guichet": Vector3(-1.2, 0.0, 1.9),
	"drapeau_poste": Vector3(3.1, 0.0, 1.2),
}

var shown: Array[String] = []


## Montre les décorations parmi `owned` (ids gagnés) ; `rewards` est la liste de data/rewards.json.
## Rappeler remplace ce qui était posé.
func show_owned(owned: Array, rewards: Array) -> void:
	for child: Node in get_children():
		child.free()
	shown.clear()
	for reward: Variant in rewards:
		if not reward is Dictionary:
			continue
		var id: String = str((reward as Dictionary).get("id", ""))
		if (reward as Dictionary).get("kind", "") != "decoration" or not owned.has(id) or not SPOTS.has(id):
			continue
		var piece: Node3D = _make(id)
		piece.name = id
		piece.position = SPOTS[id]
		add_child(piece)
		shown.append(id)


func _make(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"plante_guichet":
			root.add_child(_part(_cylinder(0.22, 0.28, 0.4), Vector3(0, 0.2, 0), Palette.TERRACOTTA))
			root.add_child(_part(_sphere(0.34), Vector3(0, 0.62, 0), Palette.SYLLABLE_A))
		"drapeau_poste":
			root.add_child(_part(_cylinder(0.04, 0.04, 2.6), Vector3(0, 1.3, 0), Palette.SEPIA))
			var flag: MeshInstance3D = _part(_box(Vector3(0.9, 0.55, 0.03)), Vector3(0.47, 2.25, 0), Palette.TERRACOTTA)
			root.add_child(flag)
	return root


func _part(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	instance.material_override = material
	return instance


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
