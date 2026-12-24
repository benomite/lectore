class_name WeekConversation
extends RefCounted
## La semaine par la conversation (#133) : le parent parle, le LLM répond par un message court
## et un brouillon de semaine (≈ 10 mots avec leurs syllabes, une règle du catalogue ou une
## règle nouvelle). Logique pure : pas de HTTP, pas d'écran. Le texte de la réponse vient d'ailleurs
## (la couche fournisseur du LLM, ou une réponse simulée dans les tests).
##
## Le LLM remplit des formats existants (gabarits du registre, catalogue de règles, schémas de
## domaine, schéma de semaine) ; tout ce qui sort de ces formats est refusé.

const RULES_DIR: String = "res://data/rules"
const USER_RULES_DIR: String = "user://rules"
const DOMAIN_SCHEMAS_DIR: String = "res://data/schemas/rules"
const WEEK_SCHEMA_PATH: String = "res://data/schemas/week.schema.json"
const RULE_SCHEMA_PATH: String = "res://data/schemas/rule.schema.json"

## Origine d'une règle écrite par le LLM (à signaler au parent, jamais mêlée au format de la règle).
const DRAFTED_BY_LLM: String = "llm"

## Nombre de réponses invalides de suite avant de renoncer et de rendre la main au parent.
const MAX_REASKS: int = 2

const FALLBACK_MESSAGE: String = "Je n'arrive pas à préparer la liste : tu peux écrire les mots toi-même."

var _registry: ExerciseRegistry
var _rules: Array[Dictionary]
var _domain_schemas: Dictionary
var _week_schema: Dictionary
var _history: Array[Dictionary] = []  # [{ role: "user"|"assistant", content }]
var _draft: Dictionary = {}
var _failures: int = 0


func _init(registry: ExerciseRegistry, rules: Array[Dictionary], domain_schemas: Dictionary, week_schema: Dictionary) -> void:
	_registry = registry
	_rules = rules
	_domain_schemas = domain_schemas
	_week_schema = week_schema


## La conversation avec les données du jeu : registre, catalogue (res:// puis user://), schémas.
static func create_default() -> WeekConversation:
	return WeekConversation.new(ExerciseRegistry.create_default(), load_rules(), load_domain_schemas(), load_week_schema())


# --- Données vivantes -------------------------------------------------------------------------


## Le JSON d'un texte, ou null s'il est invalide (sans rien écrire dans le journal du moteur).
static func parse_text(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


static func load_json_file(path: String) -> Variant:
	return parse_text(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


## Les règles complètes du catalogue (res://data/rules puis user://rules ; la première d'un id gagne).
static func load_rules(dirs: Array = [RULES_DIR, USER_RULES_DIR]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for dir: String in dirs:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".json"):
				continue
			var data: Variant = parse_text(FileAccess.get_file_as_string(dir.path_join(file)))
			if not data is Dictionary or not (data as Dictionary).has("id") or seen.has(str(data["id"])):
				continue
			seen[str(data["id"])] = true
			out.append(data)
	return out


## Les schémas d'items par domaine : `{ "accords_gn": { schéma } }`.
static func load_domain_schemas(dir: String = DOMAIN_SCHEMAS_DIR) -> Dictionary:
	var out: Dictionary = {}
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".schema.json"):
			continue
		var data: Variant = parse_text(FileAccess.get_file_as_string(dir.path_join(file)))
		if data is Dictionary:
			out[file.trim_suffix(".schema.json")] = data
	return out


static func load_week_schema(path: String = WEEK_SCHEMA_PATH) -> Dictionary:
	var data: Variant = parse_text(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


# --- Le prompt --------------------------------------------------------------------------------


## Le prompt système, construit des données vivantes : seuls les gabarits du registre y figurent.
func system_prompt() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Tu aides un parent à préparer la semaine d'un enfant de 8 ans en difficulté de lecture et d'orthographe : une liste d'environ 10 mots de dictée (chacun découpé en syllabes) et, si utile, une règle de grammaire.")
	lines.append("Tu réponds en français, avec chaleur et simplicité. Tu remplis des formats qui existent déjà : tu n'inventes jamais une mécanique, un gabarit d'exercice ou un champ.")
	lines.append("")
	lines.append("## Gabarits d'exercice disponibles (et les étapes du mot qu'ils couvrent)")
	for id: String in _registry.ids():
		lines.append("- %s : %s" % [id, ", ".join(_registry.stages_of(id))])
	lines.append("")
	lines.append("## Catalogue des règles (utilise leur id tel quel quand l'une convient)")
	if _rules.is_empty():
		lines.append("(aucune règle)")
	for rule: Dictionary in _rules:
		var items: Array = rule.get("items", [])
		lines.append("- %s : %s (domaine %s, gabarits %s, %d items). %s" % [
			rule.get("id", ""), rule.get("title", ""), rule.get("domain", ""),
			", ".join(PackedStringArray(rule.get("templates", []))), items.size(), rule.get("explanation", ""),
		])
	lines.append("")
	lines.append("## Schémas des items de règle, par domaine")
	for domain: String in _domain_schemas:
		lines.append("- %s : %s" % [domain, JSON.stringify(_domain_schemas[domain])])
	lines.append("")
	lines.append("## Format d'une règle nouvelle (si aucune du catalogue ne convient)")
	lines.append(JSON.stringify({
		"version": 1, "id": "identifiant_en_minuscules", "title": "…", "domain": "un domaine ci-dessus",
		"templates": ["des gabarits ci-dessus"], "explanation": "une phrase pour l'enfant", "items": [{"…": "selon le schéma du domaine"}],
	}))
	lines.append("")
	lines.append("## Format de la liste de la semaine (schéma)")
	lines.append(JSON.stringify(_week_schema))
	lines.append("")
	lines.append("## Ta réponse")
	lines.append("Réponds toujours par UN bloc de code ```json contenant exactement :")
	lines.append(JSON.stringify({
		"message": "un message court en français pour le parent",
		"draft": {
			"words": [{"text": "chapeau", "syllables": ["cha", "peau"]}],
			"rule_id": "id d'une règle du catalogue (facultatif)",
			"new_rule": "une règle au format ci-dessus (facultatif, à la place de rule_id)",
		},
	}))
	lines.append("- Les syllabes remises bout à bout redonnent exactement le mot.")
	lines.append("- Environ 10 mots, sauf si le parent en donne moins ou plus.")
	lines.append("- Quand le parent corrige (un mot, une orthographe, une règle), renvoie le brouillon complet corrigé.")
	lines.append("- Si tu poses seulement une question, omets `draft`.")
	return "\n".join(lines)


# --- Historique -------------------------------------------------------------------------------


## Le parent parle (message, correction, « ok »…). Tout l'historique est renvoyé à chaque tour.
func parent_says(text: String) -> void:
	_history.append({"role": "user", "content": text})


## Ce qu'on envoie au LLM : le prompt système et tout l'historique.
func request() -> Dictionary:
	return {"system": system_prompt(), "messages": _history.duplicate(true)}


func history() -> Array[Dictionary]:
	return _history


func draft() -> Dictionary:
	return _draft


# --- La réponse du LLM ------------------------------------------------------------------------


## Prend la réponse brute du LLM. Rend `{ status, message, errors, reask }` :
## - `draft` : brouillon valide (désormais `draft()`), `message` pour le parent ;
## - `message` : le LLM n'a posé qu'une question, sans brouillon ;
## - `invalid` : réponse refusée ; `reask` est le message renvoyé au LLM (ajouté à l'historique) ;
## - `fallback` : trop d'échecs de suite, `message` est le message du parent à afficher.
func receive(raw_reply: String) -> Dictionary:
	_history.append({"role": "assistant", "content": raw_reply})
	var parsed: Dictionary = parse_reply(raw_reply)
	if parsed["errors"].is_empty():
		_failures = 0
		if parsed["draft"].is_empty():
			return {"status": "message", "message": parsed["message"], "errors": [], "reask": ""}
		_draft = parsed["draft"]
		return {"status": "draft", "message": parsed["message"], "errors": [], "reask": ""}
	_failures += 1
	if _failures > MAX_REASKS:
		_failures = 0
		return {"status": "fallback", "message": FALLBACK_MESSAGE, "errors": parsed["errors"], "reask": ""}
	var reask: String = reask_message(parsed["errors"])
	_history.append({"role": "user", "content": reask})
	return {"status": "invalid", "message": "", "errors": parsed["errors"], "reask": reask}


## Le message qui redemande au LLM de corriger sa réponse.
static func reask_message(errors: Array) -> String:
	var lines: PackedStringArray = PackedStringArray(["Ta réponse ne peut pas être utilisée :"])
	for error: Variant in errors:
		lines.append("- %s" % str(error))
	lines.append("Renvoie la réponse complète corrigée, dans un bloc de code ```json au format demandé.")
	return "\n".join(lines)


## Lit et valide une réponse. `{ message, draft, errors }` ; `draft` est vide s'il n'y en a pas ou
## s'il est invalide. Le brouillon : `{ words: [{ id, text, syllables }], rule_id, new_rule, flags }`.
func parse_reply(raw: String) -> Dictionary:
	var errors: Array[String] = []
	var body: Variant = parse_text(extract_json(raw))
	if not body is Dictionary:
		errors.append("la réponse n'est pas un objet JSON dans un bloc de code ```json")
		return {"message": "", "draft": {}, "errors": errors}
	var message: String = str((body as Dictionary).get("message", "")).strip_edges()
	if message == "":
		errors.append("`message` (texte court pour le parent) manque")
	var checked: Dictionary = {}
	var raw_draft: Variant = (body as Dictionary).get("draft")
	if raw_draft != null:
		if raw_draft is Dictionary:
			checked = _validate_draft(raw_draft, errors)
		else:
			errors.append("`draft` doit être un objet")
	return {"message": message, "draft": checked if errors.is_empty() else {}, "errors": errors}


## Le JSON d'une réponse : le premier bloc ```json (ou ```), sinon du premier « { » au dernier « } ».
static func extract_json(raw: String) -> String:
	var open: int = raw.find("```")
	if open >= 0:
		var start: int = raw.find("\n", open)
		var close: int = raw.find("```", open + 3)
		if start >= 0 and close > start:
			return raw.substr(start + 1, close - start - 1).strip_edges()
	var first: int = raw.find("{")
	var last: int = raw.rfind("}")
	if first >= 0 and last > first:
		return raw.substr(first, last - first + 1)
	return raw.strip_edges()


func _validate_draft(raw_draft: Dictionary, errors: Array[String]) -> Dictionary:
	var words: Array = []
	var raw_words: Variant = raw_draft.get("words")
	if not raw_words is Array or (raw_words as Array).is_empty():
		errors.append("`draft.words` doit être une liste non vide")
	else:
		if (raw_words as Array).size() > WeekEntry.MAX_WORDS:
			errors.append("trop de mots (%d au plus)" % WeekEntry.MAX_WORDS)
		var seen: Dictionary = {}
		for raw_word: Variant in raw_words:
			var word: Dictionary = _validate_word(raw_word, seen, errors)
			if not word.is_empty():
				words.append(word)

	var rule_id: String = ""
	var new_rule: Dictionary = {}
	var has_rule_id: bool = raw_draft.get("rule_id") != null and str(raw_draft["rule_id"]) != ""
	var has_new_rule: bool = raw_draft.get("new_rule") != null
	if has_rule_id and has_new_rule:
		errors.append("donne `rule_id` OU `new_rule`, pas les deux")
	elif has_rule_id:
		rule_id = str(raw_draft["rule_id"])
		if not _catalogue_ids().has(rule_id):
			errors.append("la règle « %s » n'existe pas dans le catalogue (ids : %s)" % [rule_id, ", ".join(_catalogue_ids())])
	elif has_new_rule:
		if raw_draft["new_rule"] is Dictionary:
			new_rule = raw_draft["new_rule"]
			errors.append_array(rule_errors(new_rule))
			rule_id = str(new_rule.get("id", ""))
		else:
			errors.append("`new_rule` doit être un objet au format de règle")
	if not errors.is_empty():
		return {}
	return {
		"words": words,
		"rule_id": rule_id,
		"new_rule": new_rule,
		# Ce qui ne vient pas du catalogue, pour que l'écran le signale au parent.
		"flags": {"new_rule": not new_rule.is_empty(), "rule_drafted_by": DRAFTED_BY_LLM if not new_rule.is_empty() else "", "new_items": _new_items(new_rule)},
	}


func _validate_word(raw_word: Variant, seen: Dictionary, errors: Array[String]) -> Dictionary:
	if not raw_word is Dictionary:
		errors.append("chaque mot doit être un objet { text, syllables }")
		return {}
	var entry: Dictionary = raw_word
	var text: String = " ".join(str(entry.get("text", "")).strip_edges().split(" ", false))
	if text == "":
		errors.append("un mot n'a pas de `text`")
		return {}
	var id: String = WeekImport.make_id(text)
	if id == "":
		errors.append("« %s » ne donne pas d'identifiant" % text)
		return {}
	if entry.has("id") and str(entry["id"]) != id:
		errors.append("l'id de « %s » doit être « %s » (et non « %s »)" % [text, id, str(entry["id"])])
	if seen.has(id):
		errors.append("le mot « %s » est en double" % text)
	seen[id] = true
	var syllables: Variant = entry.get("syllables")
	if not syllables is Array or (syllables as Array).is_empty():
		errors.append("« %s » : `syllables` doit être une liste non vide" % text)
		return {}
	var parts: Array = []
	for syllable: Variant in syllables:
		if not syllable is String or (syllable as String) == "":
			errors.append("« %s » : une syllabe est vide ou n'est pas un texte" % text)
			return {}
		parts.append(syllable)
	var joined: String = WeekEntry.letters_of(parts)
	if joined.to_lower() != text.replace(" ", "").to_lower():
		errors.append("« %s » : les syllabes %s font « %s », pas « %s »" % [text, JSON.stringify(parts), joined, text.replace(" ", "")])
		return {}
	return {"id": id, "text": text, "syllables": parts}


## Ce qui ne va pas dans une règle au format du catalogue ; vide si elle est bonne.
func rule_errors(rule: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var rule_schema: Dictionary = load_json_file(RULE_SCHEMA_PATH)
	errors.append_array(schema_errors(rule, rule_schema, "new_rule"))
	if not errors.is_empty():
		return errors
	if _catalogue_ids().has(str(rule["id"])):
		errors.append("`new_rule.id` « %s » existe déjà dans le catalogue : choisis un autre id, ou utilise `rule_id`" % rule["id"])
	for template: Variant in rule["templates"]:
		if not _registry.has(str(template)):
			errors.append("le gabarit « %s » n'existe pas (gabarits : %s)" % [template, ", ".join(_registry.ids())])
	var domain: String = str(rule["domain"])
	if not _domain_schemas.has(domain):
		errors.append("le domaine « %s » n'existe pas (domaines : %s)" % [domain, ", ".join(PackedStringArray(_domain_schemas.keys()))])
		return errors
	var index: int = 0
	for item: Variant in rule["items"]:
		errors.append_array(schema_errors(item, _domain_schemas[domain], "new_rule.items[%d]" % index))
		index += 1
	return errors


func _catalogue_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for rule: Dictionary in _rules:
		out.append(str(rule.get("id", "")))
	return out


## Les items qui ne viennent pas du catalogue : tous ceux d'une règle nouvelle.
static func _new_items(new_rule: Dictionary) -> Array:
	return (new_rule.get("items", []) as Array).duplicate(true) if not new_rule.is_empty() else []


# --- L'acceptation ----------------------------------------------------------------------------


## Le parent accepte (« ok ») : la semaine finale et la règle à enregistrer, s'il y en a une.
## `{ ok, week, rule, rule_drafted_by, errors }` ; `rule` est vide quand la règle vient du catalogue.
func accept(week: String, created_at: String) -> Dictionary:
	if _draft.is_empty():
		return {"ok": false, "week": {}, "rule": {}, "rule_drafted_by": "", "errors": ["aucun brouillon à accepter"]}
	var entries: Array = _draft["words"]
	var data: Dictionary = WeekEntry.build(entries, str(_draft["rule_id"]), week, created_at)
	var errors: Array[String] = schema_errors(data, _week_schema, "week")
	if not errors.is_empty():
		return {"ok": false, "week": {}, "rule": {}, "rule_drafted_by": "", "errors": errors}
	var rule: Dictionary = (_draft["new_rule"] as Dictionary).duplicate(true)
	return {"ok": true, "week": data, "rule": rule, "rule_drafted_by": DRAFTED_BY_LLM if not rule.is_empty() else "", "errors": []}


# --- Validateur de schéma JSON (le sous-ensemble des schémas du dépôt) --------------------------


## Les écarts de `value` au `schema` : type, const, required, additionalProperties, properties,
## items, minItems, maxItems, minLength, pattern, minimum. Vide si la valeur est conforme.
static func schema_errors(value: Variant, schema: Dictionary, path: String = "$") -> Array[String]:
	var errors: Array[String] = []
	if schema.has("const") and value != schema["const"]:
		errors.append("%s : doit valoir %s" % [path, str(schema["const"])])
	if schema.has("type") and not _has_type(value, str(schema["type"])):
		errors.append("%s : doit être de type %s" % [path, schema["type"]])
		return errors
	if value is String:
		var text: String = value
		if schema.has("minLength") and text.length() < int(schema["minLength"]):
			errors.append("%s : trop court" % path)
		if schema.has("pattern") and RegEx.create_from_string(str(schema["pattern"])).search(text) == null:
			errors.append("%s : « %s » ne respecte pas le format %s" % [path, text, schema["pattern"]])
	elif value is int or value is float:
		if schema.has("minimum") and float(value) < float(schema["minimum"]):
			errors.append("%s : trop petit" % path)
	elif value is Array:
		var list: Array = value
		if schema.has("minItems") and list.size() < int(schema["minItems"]):
			errors.append("%s : au moins %d éléments" % [path, int(schema["minItems"])])
		if schema.has("maxItems") and list.size() > int(schema["maxItems"]):
			errors.append("%s : au plus %d éléments" % [path, int(schema["maxItems"])])
		if schema.has("items"):
			for index: int in list.size():
				errors.append_array(schema_errors(list[index], schema["items"], "%s[%d]" % [path, index]))
	elif value is Dictionary:
		var dict: Dictionary = value
		for key: Variant in schema.get("required", []):
			if not dict.has(key):
				errors.append("%s : `%s` manque" % [path, key])
		var properties: Dictionary = schema.get("properties", {})
		for key: Variant in dict:
			if properties.has(key):
				errors.append_array(schema_errors(dict[key], properties[key], "%s.%s" % [path, key]))
			elif schema.get("additionalProperties", true) == false:
				errors.append("%s : champ inconnu `%s`" % [path, key])
	return errors


static func _has_type(value: Variant, type: String) -> bool:
	match type:
		"object":
			return value is Dictionary
		"array":
			return value is Array
		"string":
			return value is String
		"integer":
			return value is int or (value is float and is_equal_approx(fmod(value, 1.0), 0.0))
		"number":
			return value is int or value is float
		"boolean":
			return value is bool
	return true
