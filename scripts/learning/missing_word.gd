class_name MissingWord
extends RefCounted
## Logique pure du gabarit `missing_word` (docs/02) : la lettre d'un habitant a perdu un mot ;
## l'enfant le choisit parmi deux ou trois mots qui se confondent (« a / est », « a / à »,
## « est / et »). Les phrases et les indices viennent du champ `gaps` d'une règle (docs/05).

const TEMPLATE: String = "missing_word"
const BLANK: String = "___"
## Le trou tel que la voix le lit : la phrase reste en suspens, la réponse n'est pas dite.
const SPOKEN_BLANK: String = "…"


## Les phrases à trou d'une règle, prêtes pour un ExerciseRequest. L'id d'un item est celui de
## la phrase complète (« papi_gaston_a_un_grand_potager »).
static func items_from_rule(rule: Dictionary) -> Array[Dictionary]:
	var gaps: Dictionary = rule.get("gaps", {})
	var hints: Dictionary = gaps.get("hints", {})
	var out: Array[Dictionary] = []
	for raw: Variant in gaps.get("sentences", []):
		if not (raw is Dictionary and str(raw.get("text", "")).contains(BLANK) and raw.has("answer")):
			continue
		var text: String = str(raw["text"])
		var answer: String = str(raw["answer"])
		out.append({
			"id": WeekImport.make_id(filled(text, answer)),
			"rule_id": str(rule.get("id", "")),
			"text": PostmanName.fill(text),
			"answer": answer,
			"decoys": PackedStringArray(raw.get("decoys", [])),
			"hint": str(hints.get(answer, "")),
		})
	return out


## La phrase avec `word` dans le trou.
static func filled(text: String, word: String) -> String:
	return text.replace(BLANK, word)


## La phrase à trou telle que la voix la lit.
static func spoken_blank(text: String) -> String:
	return text.replace(BLANK, SPOKEN_BLANK)


## Vrai si la phrase de l'item contient le mot `word_id` de la liste hebdo (WeekImport.make_id).
static func mentions(item: Dictionary, word_id: String) -> bool:
	return ("_%s_" % item.get("id", "")).contains("_%s_" % word_id)


## Une question : la phrase à trou, le bon mot et les choix mélangés.
## `help_level` >= 2 : un seul intrus (docs/02, « moins d'intrus »).
static func build(item: Dictionary, help_level: int, seed: int) -> Dictionary:
	var answer: String = str(item.get("answer", ""))
	var text: String = str(item.get("text", ""))
	var offer: Dictionary = ConjugationChoice.offered(answer, item.get("decoys", PackedStringArray()), help_level, seed)
	return {
		"answer": answer,
		"decoys": offer["decoys"],
		"choices": offer["choices"],
		"sentence_blank": text,
		"prompt": spoken_blank(text),
		"sentence_full": filled(text, answer),
		"hint": str(item.get("hint", "")),
		"lesson": str(item.get("hint", "")),
	}
