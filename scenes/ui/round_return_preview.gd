extends Control
## Aperçu déterministe de l'écran de retour (l'outil de capture rend cette scène) : une vraie
## récompense (`plante_guichet`), les vraies lignes de data/round.json, le tampon posé et la
## récompense à sa taille finale. Rien n'est lu à voix haute ici.

const LINES_PATH: String = "res://data/round.json"
const REWARDS_PATH: String = "res://data/rewards.json"
const REWARD_ID: String = "plante_guichet"


func _ready() -> void:
	var view: RoundReturn = (load("res://scenes/ui/round_return.tscn") as PackedScene).instantiate() as RoundReturn
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.speaker = func(_text: String) -> void: pass
	add_child(view)
	var lines: Dictionary = _read(LINES_PATH).get("lines", {})
	var reward: Dictionary = {}
	for entry: Variant in _read(REWARDS_PATH).get("rewards", []):
		if entry is Dictionary and (entry as Dictionary).get("id", "") == REWARD_ID:
			reward = entry
	view.open({"stamps": 3, "reward": reward}, lines)
	# Les animations (tampon, récompense) sont menées à leur fin : même image à chaque rendu.
	await get_tree().process_frame
	for tween: Tween in get_tree().get_processed_tweens():
		tween.custom_step(10.0)


func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}
