class_name RuleCatalog
extends RefCounted
## Le catalogue des règles tel que le parent le choisit : un identifiant, un titre et une phrase
## d'explication (docs/06 « Nouvelle semaine »). Il lit les règles du jeu (res://data/rules) et
## celles enregistrées sur la machine du parent (user://rules, rédigées par le LLM) : ces
## dernières portent `origin = "llm"` pour être signalées au parent. Une règle du jeu garde
## toujours son identifiant : une règle du parent qui le reprend est ignorée.

const DIR: String = "res://data/rules"
const USER_DIR: String = "user://rules"
const ORIGIN_CATALOGUE: String = "catalogue"
const ORIGIN_LLM: String = "llm"


## Les gabarits qui jouent la règle `rule_id` (champ `templates` de son JSON, règle du jeu ou du parent) ; vide si la règle est inconnue.
static func templates_of(rule_id: String, dir: String = DIR, user_dir: String = USER_DIR) -> PackedStringArray:
	if rule_id == "":
		return PackedStringArray()
	return PackedStringArray(load_rule(rule_id, dir, user_dir).get("templates", []))


## `[{ id, title, explanation, origin }]`, triées par titre.
static func list(dir: String = DIR, user_dir: String = USER_DIR) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rule: Dictionary in _all(dir, user_dir):
		out.append({"id": str(rule["id"]), "title": str(rule["title"]), "explanation": str(rule.get("explanation", "")), "origin": str(rule["origin"])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["title"]) < str(b["title"]))
	return out


## La règle entière d'identifiant `id` (avec son `origin`), `{}` si elle n'existe pas.
static func load_rule(id: String, dir: String = DIR, user_dir: String = USER_DIR) -> Dictionary:
	for rule: Dictionary in _all(dir, user_dir):
		if str(rule["id"]) == id:
			return rule
	return {}


## Enregistre une règle sur la machine du parent, sous `user_dir/<id>.json`. Rien n'est écrit si la
## règle est invalide ou si son identifiant est celui d'une règle du jeu.
## Rend `{ "ok": bool, "errors": PackedStringArray, "path": String }`.
static func save(rule: Dictionary, registry: ExerciseRegistry = null, dir: String = DIR, user_dir: String = USER_DIR) -> Dictionary:
	var errors: PackedStringArray = RuleValidator.validate(rule, registry)
	if errors.is_empty() and not _read_catalogue(dir, str(rule["id"])).is_empty():
		errors.append("L'identifiant « %s » est déjà pris par une règle du jeu : choisis-en un autre." % rule["id"])
	if not errors.is_empty():
		return {"ok": false, "errors": errors, "path": ""}
	var data: Dictionary = rule.duplicate(true)
	data["origin"] = ORIGIN_LLM
	var path: String = user_dir.path_join("%s.json" % data["id"])
	DirAccess.make_dir_recursive_absolute(user_dir)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "errors": PackedStringArray(["Impossible d'écrire la règle sur cet ordinateur."]), "path": ""}
	file.store_string(JSON.stringify(data, "\t") + "\n")
	file.close()
	return {"ok": true, "errors": PackedStringArray(), "path": path}


## Toutes les règles lisibles : celles du jeu d'abord, puis celles du parent dont l'id est libre.
static func _all(dir: String, user_dir: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for rule: Dictionary in _read_dir(dir, ORIGIN_CATALOGUE):
		seen[str(rule["id"])] = true
		out.append(rule)
	for rule: Dictionary in _read_dir(user_dir, ORIGIN_LLM):
		if seen.has(str(rule["id"])):
			continue
		seen[str(rule["id"])] = true
		out.append(rule)
	return out


static func _read_catalogue(dir: String, id: String) -> Dictionary:
	for rule: Dictionary in _read_dir(dir, ORIGIN_CATALOGUE):
		if str(rule["id"]) == id:
			return rule
	return {}


## Les règles d'un dossier. Un fichier illisible ou sans `id` / `title` est ignoré. L'origine d'un
## dossier est celle du dossier : un fichier du parent ne peut pas se dire « catalogue ».
static func _read_dir(dir: String, origin: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var files: PackedStringArray = DirAccess.get_files_at(dir)
	files.sort()
	for file: String in files:
		if not file.ends_with(".json"):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(dir.path_join(file))) != OK or not json.data is Dictionary:
			continue
		var data: Dictionary = json.data
		if not data.has("id") or not data.has("title"):
			continue
		data["origin"] = origin
		out.append(data)
	return out
