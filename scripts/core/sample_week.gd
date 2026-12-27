class_name SampleWeek
extends RefCounted
## Le contenu d'exemple (data/week_sample.json, data/rewards.json) dont se remplit un écran
## ouvert seul, sans tournée en cours : la revue en capture (tools/capture_proof.py) ouvre chaque
## scène telle quelle, et un écran qui attend les données d'une tournée y resterait vide.
## Dans une vraie tournée, l'écran n'est jamais ouvert seul : il montre les données de la tournée.

const WEEK_PATH: String = "res://data/week_sample.json"
const REWARDS_PATH: String = "res://data/rewards.json"
const LINES_PATH: String = "res://data/round.json"
const SAMPLE_SEED: int = 4


## Vrai quand la scène est lancée seule (enfant direct de la racine), donc sans tournée.
static func is_standalone(node: Node) -> bool:
	return node.is_inside_tree() and node.get_parent() == node.get_tree().root


## Les mots de la semaine d'exemple (fiches docs/05), des copies.
static func words() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))
	if data is Dictionary:
		for word: Variant in (data as Dictionary).get("words", []):
			if word is Dictionary:
				out.append((word as Dictionary).duplicate(true))
	return out


## Une demande d'exercice sur les mots d'exemple ; `count` mots au plus.
static func request_for(template_id: String, count: int) -> ExerciseRequest:
	var all_words: Array[Dictionary] = words()
	var request := ExerciseRequest.new(template_id, all_words.slice(0, count), 0, null, SAMPLE_SEED)
	request.decoys = all_words.slice(count)
	return request


## Le bilan d'une tournée d'exemple, dans la forme de SessionDirector.finish_round().
static func round_summary() -> Dictionary:
	var reward: Dictionary = {}
	var notable: Dictionary = {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH))
	if data is Dictionary:
		var list: Array = (data as Dictionary).get("rewards", [])
		if not list.is_empty() and list[0] is Dictionary:
			reward = list[0]
		var notables: Array = (data as Dictionary).get("notable", [])
		if not notables.is_empty() and notables[0] is Dictionary:
			notable = notables[0]
	return {"stamps": 3, "reward": reward, "notable": notable}


## Les répliques de data/round.json.
static func round_lines() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	return (data as Dictionary).get("lines", {}) if data is Dictionary else {}
