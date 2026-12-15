extends Node
## Autoload Progress : fiches de progression par mot (docs/04, format docs/05).
## SessionDirector lui transmet les résultats d'exercice ; la logique est dans WordProgress.
## La sauvegarde sur disque viendra avec GameState (P1-12).

## id de mot -> fiche (WordProgress).
var words: Dictionary = {}


func get_record(id: String) -> Dictionary:
	return words.get(id, {})


## Met à jour les fiches des mots touchés par `results` (un ExerciseResult par item).
func apply_results(results: Array, template_id: String, date: String, session_id: String) -> void:
	for result: ExerciseResult in results:
		if result.item_id == "":
			continue
		var record: Dictionary = words.get(result.item_id, {})
		if record.is_empty():
			record = WordProgress.new_record(date)
		words[result.item_id] = WordProgress.apply_result(record, result, template_id, date, session_id)


func to_dict() -> Dictionary:
	return {"version": 1, "words": words.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	words = data.get("words", {}).duplicate(true)
