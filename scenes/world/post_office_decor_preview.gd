extends Control
## Aperçu déterministe du bureau de poste décoré (l'outil de capture rend cette scène) : le village
## aquarelle cadré sur le bureau, avec les deux décorations gagnées, pour juger leurs `SPOTS` face à
## la boîte aux lettres et au colis peints.

const REWARDS_PATH: String = "res://data/rewards.json"


func _ready() -> void:
	var village: Control = (load("res://scenes/world/test_village.tscn") as PackedScene).instantiate() as Control
	add_child(village)
	var office: Node = village.get_node("WorldView/World/TestVillageWorld/PostOffice")
	var decor := PostOfficeDecor.new()
	decor.name = "Decor"
	office.add_child(decor)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH))
	var rewards: Array = (data as Dictionary).get("rewards", []) if data is Dictionary else []
	decor.show_owned(["plante_guichet", "drapeau_poste"], rewards)
