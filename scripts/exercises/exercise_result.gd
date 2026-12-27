class_name ExerciseResult
extends RefCounted
## Ce qu'un gabarit rend pour un item (docs/02, « Contrat d'un gabarit »).
## Les gabarits n'écrivent jamais dans Progress : SessionDirector transmet ces résultats.

var item_id: String = ""
## Réussi par l'enfant lui-même (faux si la réponse a dû être montrée).
var success: bool = false
## Nombre d'essais, la validation de la réponse montrée non comprise.
var attempts: int = 0
## Aides données, dans l'ordre (`colored_syllables`, `first_letter`, `answer_shown`…).
var help_used: Array[String] = []
## Chaque mauvaise réponse choisie ou construite par l'enfant, dans l'ordre, telle qu'elle
## lui était montrée (« chapo »). Vide pour une réussite du premier coup.
var wrong: Array[String] = []
var duration_s: float = 0.0


static func from_dict(data: Dictionary) -> ExerciseResult:
	var result := ExerciseResult.new()
	result.item_id = str(data.get("item_id", ""))
	result.success = bool(data.get("success", false))
	result.attempts = int(data.get("attempts", 0))
	for help: Variant in data.get("help_used", []):
		result.help_used.append(str(help))
	for answer: Variant in data.get("wrong", []):
		result.wrong.append(str(answer))
	result.duration_s = float(data.get("duration_s", 0.0))
	return result


func to_dict() -> Dictionary:
	return {
		"item_id": item_id,
		"success": success,
		"attempts": attempts,
		"help_used": help_used.duplicate(),
		"wrong": wrong.duplicate(),
		"duration_s": duration_s,
	}
