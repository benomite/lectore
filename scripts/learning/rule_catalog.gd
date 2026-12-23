class_name RuleCatalog
extends RefCounted
## Le catalogue des règles (res://data/rules/*.json) tel que le parent le choisit : un
## identifiant, un titre et une phrase d'explication (docs/06 « Nouvelle semaine »).

const DIR: String = "res://data/rules"


## `[{ id, title, explanation }]`, triées par titre.
static func list(dir: String = DIR) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".json"):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(dir.path_join(file))) != OK or not json.data is Dictionary:
			continue
		var data: Dictionary = json.data
		if not data.has("id") or not data.has("title"):
			continue
		out.append({"id": str(data["id"]), "title": str(data["title"]), "explanation": str(data.get("explanation", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["title"]) < str(b["title"]))
	return out
