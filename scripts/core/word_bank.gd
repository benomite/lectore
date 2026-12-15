extends Node
## Autoload WordBank : les mots de la semaine (docs/04, docs/05).
## Charge la liste active depuis un fichier JSON ; convertit l'import texte du parent.

const WEEKS_DIR: String = "user://weeks"
const IMPORT_PATH: String = "user://weeks/import.txt"
const FALLBACK_PATH: String = "res://data/wordlists/exemple/semaine-exemple.json"

var week: String = ""
var rule_id: String = ""
var words: Array = []


## Charge un fichier de liste hebdo. Retourne false si illisible ou invalide.
func load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("words") or not data.has("week"):
		return false
	week = data["week"]
	rule_id = data.get("rule_id", "")
	words = data["words"]
	return true


## Convertit `import.txt` (s'il existe) en `user://weeks/<semaine>.json`.
## Retourne le chemin écrit, ou "" s'il n'y a rien à importer.
func import_text_file(path: String = IMPORT_PATH, week_id: String = "") -> String:
	if not FileAccess.file_exists(path):
		return ""
	if week_id == "":
		var now: Dictionary = Time.get_datetime_dict_from_system()
		week_id = WeekImport.iso_week(now["year"], now["month"], now["day"])
	var created: String = Time.get_datetime_string_from_system()
	var data: Dictionary = WeekImport.parse(FileAccess.get_file_as_string(path), week_id, created)
	if data["words"].is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(WEEKS_DIR)
	var out_path: String = "%s/%s.json" % [WEEKS_DIR, week_id]
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(data, "  "))
	file.close()
	return out_path


## Charge la liste la plus récente de `user://weeks/` ; à défaut, la liste d'exemple.
func load_active(dir: String = WEEKS_DIR) -> bool:
	var latest: String = ""
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json") and f > latest:
			latest = f
	if latest != "" and load_file("%s/%s" % [dir, latest]):
		return true
	return load_file(FALLBACK_PATH)


func get_words() -> Array:
	return words


func get_word(id: String) -> Dictionary:
	for w in words:
		if w["id"] == id:
			return w
	return {}


func _ready() -> void:
	import_text_file()
	load_active()
