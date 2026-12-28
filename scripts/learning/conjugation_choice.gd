class_name ConjugationChoice
extends RefCounted
## Logique pure du gabarit `wet_letter` (docs/02) : pour un verbe d'une règle du domaine
## `conjugaison` (docs/05), la bonne forme conjuguée et ses intrus, avec leurs syllabes.

const TEMPLATE: String = "wet_letter"
const BLANK: String = "___"


## Les items d'une règle du domaine `conjugaison`, prêts pour un ExerciseRequest. L'id d'un item
## est celui de « pronom + forme » (« nous_finissions »).
static func items_from_rule(rule: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Variant in rule.get("items", []):
		if not (raw is Dictionary and raw.has("pronoun") and raw.has("form")):
			continue
		out.append({
			"id": WeekImport.make_id("%s %s" % [raw["pronoun"], raw["form"]]),
			"rule_id": str(rule.get("id", "")),
			"pronoun": str(raw["pronoun"]),
			"infinitive": str(raw.get("infinitive", "")),
			"form": str(raw["form"]),
			"syllables": PackedStringArray(raw.get("syllables", [])),
			"distractors": PackedStringArray(raw.get("distractors", [])),
			"explanation": str(rule.get("explanation", "")),
		})
	return out


## Les syllabes d'une forme proposée : celles de l'item pour la bonne forme, sinon le découpage
## automatique (invariant 5).
static func syllables_of(item: Dictionary, form: String) -> PackedStringArray:
	var own: PackedStringArray = item.get("syllables", PackedStringArray())
	if form == str(item.get("form", "")) and "".join(own) == form:
		return own
	return Syllabifier.split(form)


## Le pronom et sa bonne forme (« nous sommes »).
static func phrase(item: Dictionary) -> String:
	return "%s %s" % [item.get("pronoun", ""), item.get("form", "")]


## La règle de la personne dans les mots d'un enfant : « Avec vous, être fait êtes : vous êtes. »
static func lesson_line(item: Dictionary) -> String:
	var pronoun: String = str(item.get("pronoun", ""))
	var spoken_pronoun: String = "je" if pronoun == "j'" else pronoun
	var joiner: String = "" if pronoun.ends_with("'") else " "
	var form: String = str(item.get("form", ""))
	return "Avec %s, %s fait %s : %s%s%s." % [spoken_pronoun, item.get("infinitive", ""), form, pronoun, joiner, form]


## Une question : le verbe mouillé, la bonne forme et les choix mélangés.
## `help_level` >= 2 : un seul intrus (docs/02, « moins d'intrus »).
static func build(item: Dictionary, help_level: int, seed: int) -> Dictionary:
	var answer: String = str(item.get("form", ""))
	var pronoun: String = str(item.get("pronoun", ""))
	var offer: Dictionary = offered(answer, item.get("distractors", PackedStringArray()), help_level, seed)
	var infinitive: String = str(item.get("infinitive", ""))
	return {
		"answer": answer,
		"decoys": offer["decoys"],
		"choices": offer["choices"],
		## Ce que lit le bouton de lecture sur une étiquette : le pronom et la forme.
		"phrase": phrase(item),
		"sentence_blank": "%s %s (%s)" % [pronoun, BLANK, infinitive],
		"sentence_full": phrase(item),
		"lesson": lesson_line(item),
		## La consigne lue : le verbe et le pronom, sans la réponse.
		"prompt": "Le verbe %s, avec %s." % [infinitive, pronoun],
	}


## Les intrus gardés (sans doublon ni la réponse ; un seul si `help_level` >= 2) et les choix
## mélangés à graine : `{ "decoys": PackedStringArray, "choices": PackedStringArray }`.
static func offered(answer: String, distractors: PackedStringArray, help_level: int, seed: int) -> Dictionary:
	var decoys: PackedStringArray = []
	for decoy: String in distractors:
		if decoy != "" and decoy != answer and not decoys.has(decoy):
			decoys.append(decoy)
	if help_level >= 2 and decoys.size() > 1:
		decoys = decoys.slice(0, 1)
	var choices: Array[String] = [answer]
	choices.append_array(Array(decoys))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i: int in range(choices.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = choices[i]
		choices[i] = choices[j]
		choices[j] = tmp
	return {"decoys": decoys, "choices": PackedStringArray(choices)}
