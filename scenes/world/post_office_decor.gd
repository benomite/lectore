class_name PostOfficeDecor
extends Node3D
## Les décorations gagnées, posées autour du bureau de poste (docs/01 « Décorer ») : le bureau se
## remplit à mesure des récompenses. À poser en enfant du bâtiment. Des modèles du kit Kenney peints à
## l'aquarelle (`KitModel`, #227) : ni cylindre ni sphère faits en code, ni aplat de couleur. Sans texte.

## Récompenses de genre `decoration` connues du monde : id → { position locale, constructeur }.
## Une décoration gagnée sans forme ici n'est pas dessinée (le jeu continue).
const SPOTS: Dictionary = {
	"plante_guichet": Vector3(-1.2, 0.0, 1.9),
	"drapeau_poste": Vector3(4.3, 0.0, 1.2),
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
			# Un pot : une demi-caisse de bois du kit, et une touffe de haie du kit qui en sort.
			var pot: Node3D = KitModel.place("wall-wood-block-half", Vector3.ZERO, 0.0, 0.45)
			pot.name = "Pot"
			root.add_child(pot)
			var leaves: Node3D = KitModel.place("hedge-large", Vector3(0.0, 0.22, 0.0), PI * 0.5, 0.4)
			leaves.name = "Leaves"
			root.add_child(leaves)
		"drapeau_poste":
			# Un mât de bois du kit, une bannière du kit accrochée en haut.
			var pole: Node3D = KitModel.place("pillar-wood", Vector3.ZERO, 0.0, 1.0)
			pole.name = "Pole"
			pole.scale = Vector3(0.6, 2.6, 0.6)
			root.add_child(pole)
			var flag: Node3D = KitModel.place("banner-green", Vector3(0.0, 1.9, 0.0), 0.0, 1.0)
			flag.name = "Flag"
			root.add_child(flag)
	return root
