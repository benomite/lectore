class_name RuleValidator
extends RefCounted
## Valide une règle de grammaire (data/schemas/rule.schema.json et sous-schémas de domaine)
## avant qu'elle soit enregistrée : rend des erreurs en français, lisibles par le parent.

const ORIGINS: PackedStringArray = ["catalogue", "llm"]
const FIELDS: PackedStringArray = ["version", "id", "title", "domain", "templates", "explanation", "items", "sentences", "origin", "lesson"]
const REQUIRED: PackedStringArray = ["version", "id", "title", "domain", "templates", "explanation", "items"]
## Domaines connus et ce que doit porter chacun de leurs items.
const DOMAINS: PackedStringArray = ["accords_gn", "orthographe"]
## Domaines dont les items doivent porter leur découpage en syllabes (`syllables`, docs/00 invariant 5).
const SYLLABLE_DOMAINS: PackedStringArray = ["orthographe"]


## Les erreurs de la règle ; un tableau vide veut dire « valide ». `registry` : celui du jeu par défaut.
static func validate(rule: Variant, registry: ExerciseRegistry = null) -> PackedStringArray:
	var errors := PackedStringArray()
	if not rule is Dictionary:
		errors.append("La règle n'est pas un objet JSON lisible.")
		return errors
	var data: Dictionary = rule
	if registry == null:
		registry = ExerciseRegistry.create_default()
	for key: String in REQUIRED:
		if not data.has(key):
			errors.append("Il manque le champ « %s »." % key)
	for key: Variant in data:
		if not FIELDS.has(str(key)):
			errors.append("Le champ « %s » n'existe pas dans une règle." % str(key))
	if data.has("version") and not (typeof(data["version"]) in [TYPE_INT, TYPE_FLOAT] and int(data["version"]) == 1):
		errors.append("La version doit être 1.")
	if data.has("id") and not _is_slug(data["id"]):
		errors.append("L'identifiant doit tenir en lettres minuscules, chiffres et « _ » (par exemple « pluriel_eau_aux »).")
	for key: String in ["title", "explanation"]:
		if data.has(key) and not (data[key] is String and not (data[key] as String).strip_edges().is_empty()):
			errors.append("Le champ « %s » doit être un texte non vide." % key)
	if data.has("origin") and not (data["origin"] is String and ORIGINS.has(data["origin"])):
		errors.append("L'origine doit être « catalogue » ou « llm ».")
	if data.has("templates"):
		errors += _template_errors(data["templates"], registry)
	if data.has("sentences"):
		errors += _sentence_errors(data["sentences"])
	if data.has("lesson"):
		errors += RuleLesson.errors(data["lesson"])
	if data.has("domain") and not _is_slug(data["domain"]):
		errors.append("Le domaine doit tenir en lettres minuscules, chiffres et « _ ».")
	elif data.has("domain") and not DOMAINS.has(str(data["domain"])):
		errors.append("Le domaine « %s » est inconnu (domaines connus : %s)." % [data["domain"], ", ".join(DOMAINS)])
	if data.has("items"):
		errors += _item_errors(data["items"], str(data.get("domain", "")))
	return errors


static func _is_slug(value: Variant) -> bool:
	if not value is String:
		return false
	var re := RegEx.new()
	re.compile("^[a-z0-9_]+$")
	return re.search(value) != null


static func _template_errors(templates: Variant, registry: ExerciseRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if not templates is Array or (templates as Array).is_empty():
		errors.append("La règle doit lister au moins un exercice (« templates »).")
		return errors
	for template: Variant in templates:
		if not (template is String and registry.has(template)):
			errors.append("L'exercice « %s » n'existe pas (exercices connus : %s)." % [str(template), ", ".join(registry.ids())])
	return errors


static func _sentence_errors(sentences: Variant) -> PackedStringArray:
	var errors := PackedStringArray()
	if not sentences is Array:
		errors.append("Les phrases (« sentences ») doivent former une liste.")
		return errors
	for i: int in (sentences as Array).size():
		var sentence: Variant = sentences[i]
		if not (sentence is Dictionary and sentence.get("text") is String and not (sentence["text"] as String).is_empty() and sentence.get("slots") is Array):
			errors.append("La phrase %d doit avoir un « text » et une liste « slots »." % (i + 1))
	return errors


static func _item_errors(items: Variant, domain: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if not items is Array or (items as Array).is_empty():
		errors.append("La règle n'a aucun exemple (« items » est vide ou manquant).")
		return errors
	for i: int in (items as Array).size():
		var item: Variant = items[i]
		var label: String = "L'exemple %d" % (i + 1)
		if not item is Dictionary:
			errors.append("%s n'est pas un objet." % label)
			continue
		if domain == "accords_gn":
			errors += _plural_item_errors(item, label)
		if SYLLABLE_DOMAINS.has(domain):
			errors += _syllable_item_errors(item, label)
	return errors


static func _plural_item_errors(item: Dictionary, label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var checks: Dictionary = {"singular": "^(un|une) [^ ]+$", "plural": "^des [^ ]+$"}
	var shape: Dictionary = {"singular": "« un » ou « une » puis un nom", "plural": "« des » puis un nom"}
	for key: String in checks:
		if not item.has(key):
			errors.append("%s n'a pas de « %s »." % [label, key])
			continue
		var re := RegEx.new()
		re.compile(checks[key])
		if not (item[key] is String and re.search(item[key]) != null):
			errors.append("%s : « %s » doit être %s." % [label, key, shape[key]])
	return errors


static func _syllable_item_errors(item: Dictionary, label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if not (item.get("word") is String and not (item["word"] as String).is_empty()):
		errors.append("%s n'a pas de mot (« word »)." % label)
		return errors
	var syllables: Variant = item.get("syllables")
	if not (syllables is Array and not (syllables as Array).is_empty()):
		errors.append("%s : il manque le découpage en syllabes de « %s »." % [label, item["word"]])
		return errors
	var joined: String = ""
	for syllable: Variant in syllables:
		if not (syllable is String and not (syllable as String).is_empty()):
			errors.append("%s : une syllabe de « %s » est vide." % [label, item["word"]])
			return errors
		joined += syllable
	if joined != item["word"]:
		errors.append("%s : les syllabes « %s » ne refont pas le mot « %s »." % [label, "-".join(syllables), item["word"]])
	return errors
