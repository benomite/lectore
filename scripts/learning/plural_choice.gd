class_name PluralChoice
extends RefCounted
## Logique pure du gabarit `parcel_count` (docs/02) : pour un nom de la règle `pluriel_s_x`
## et un nombre de colis, la bonne forme du nom et ses intrus.
## Intrus : l'autre nombre (« bateau » pour 3 colis) et la mauvaise terminaison du pluriel
## (« bateaus », « chatx ») : c'est la confusion s / x que vise la règle.

const BLANK: String = "___"
const DEFAULT_SENTENCE: String = "{nombre} {nom}"
const MAX_COUNT: int = 5


## Les items d'une règle du domaine `accords_gn` (docs/05 « Catalogue de règles »), prêts pour
## un ExerciseRequest. L'id d'un item est celui du nom dans la liste hebdo (WeekImport.make_id) :
## le résultat va dans la progression du mot.
static func items_from_rule(rule: Dictionary) -> Array[Dictionary]:
	var sentences: Array = rule.get("sentences", [])
	var sentence: String = str(sentences[0].get("text", DEFAULT_SENTENCE)) if not sentences.is_empty() else DEFAULT_SENTENCE
	var out: Array[Dictionary] = []
	for raw: Variant in rule.get("items", []):
		if not (raw is Dictionary and raw.has("singular") and raw.has("plural")):
			continue
		var singular: String = str(raw["singular"])
		out.append({
			"id": WeekImport.make_id(noun(singular)),
			"rule_id": str(rule.get("id", "")),
			"singular": singular,
			"plural": str(raw["plural"]),
			"explanation": str(rule.get("explanation", "")),
			"sentence": sentence,
		})
	return out


## Le nom sans son déterminant (« un bateau » -> « bateau »).
static func noun(phrase: String) -> String:
	var words: PackedStringArray = phrase.strip_edges().split(" ", false)
	return " ".join(words.slice(1)) if words.size() > 1 else phrase.strip_edges()


## Le déterminant (« une maison » -> « une »).
static func determiner(phrase: String) -> String:
	var words: PackedStringArray = phrase.strip_edges().split(" ", false)
	return words[0] if words.size() > 1 else ""


## La terminaison du pluriel échangée : -x devient -s, -s devient -x ; "" sinon.
static func swapped_plural(plural_noun: String) -> String:
	if plural_noun.ends_with("x"):
		return plural_noun.left(-1) + "s"
	if plural_noun.ends_with("s"):
		return plural_noun.left(-1) + "x"
	return ""


## Nombre de colis tiré de la graine : de 1 à MAX_COUNT.
static func pick_count(seed: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng.randi_range(1, MAX_COUNT)


## Une question : la phrase à trou, la phrase lue, la bonne forme et les choix mélangés.
## `help_level` >= 2 : un seul intrus (docs/02, « moins d'intrus »).
static func build(item: Dictionary, count: int, help_level: int, seed: int) -> Dictionary:
	count = maxi(count, 1)
	var singular: String = noun(str(item.get("singular", "")))
	var plural: String = noun(str(item.get("plural", "")))
	var answer: String = singular if count == 1 else plural
	var decoys: PackedStringArray = []
	# Le premier intrus est le plus proche, gardé quand l'aide en retire un.
	var near: String = plural if count == 1 else swapped_plural(plural)
	var far: String = swapped_plural(plural) if count == 1 else singular
	for decoy: String in [near, far]:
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
	var number: String = determiner(str(item.get("singular", ""))) if count == 1 else str(count)
	var template: String = str(item.get("sentence", DEFAULT_SENTENCE))
	return {
		"count": count,
		"answer": answer,
		"decoys": decoys,
		"choices": PackedStringArray(choices),
		## Le nombre et le nom, relus après une erreur (« 3 bateaux ») : s et x ne s'entendent pas.
		"phrase": "%s %s" % [number, answer],
		"sentence_blank": template.format({"nombre": number, "nom": BLANK}),
		"sentence_full": template.format({"nombre": number, "nom": answer}),
	}
