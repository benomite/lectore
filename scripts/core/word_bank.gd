extends Node
## Autoload WordBank : les mots de la semaine (docs/04, docs/05).
## Charge la liste active depuis un fichier JSON ; convertit l'import texte du parent.

const WEEKS_DIR: String = "user://weeks"
const IMPORT_PATH: String = "user://weeks/import.txt"
const FALLBACK_PATH: String = "res://data/wordlists/exemple/semaine-exemple.json"

var week: String = ""
var rule_id: String = ""
var words: Array = []
## Les mots des semaines passées, à réviser (voir `load_active`).
var revision_words: Array = []

const REVISION_MAX: int = 10

## Où le parent enregistre ses listes (les tests le déplacent).
var weeks_dir: String = WEEKS_DIR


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
## N'écrase jamais un JSON existant (corrections du parent) et consomme `import.txt`
## après succès (renommé en `import.done.txt`) : l'import ne se rejoue pas à chaque lancement.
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
	var out_dir: String = path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var out_path: String = "%s/%s.json" % [out_dir, week_id]
	if FileAccess.file_exists(out_path):
		return ""
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(data, "  "))
	file.close()
	DirAccess.rename_absolute(path, path.get_basename() + ".done.txt")
	return out_path


## Charge la liste la plus récente de `user://weeks/` ; à défaut, la liste d'exemple.
## Les mots des listes précédentes (hors ceux de la liste active) vont dans `revision_words`.
func load_active(dir: String = WEEKS_DIR) -> bool:
	revision_words = []
	var files: PackedStringArray = _week_files(dir)
	if not files.is_empty() and load_file("%s/%s" % [dir, files[files.size() - 1]]):
		_collect_revision(dir, files)
		return true
	return load_file(FALLBACK_PATH)


## Écrit la liste que le parent vient de valider (espace parent, docs/06) et en fait la liste
## active ; les mots de la liste d'avant partent en révision. Une liste de la même semaine ne
## remplace jamais la précédente : elle prend le fichier suivant (`2026-W51_02.json`).
## Retourne le chemin écrit, ou "" si l'écriture a échoué.
func save_week(data: Dictionary, dir: String = "") -> String:
	if dir == "":
		dir = weeks_dir
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return ""
	var base: String = str(data["week"])
	var path: String = "%s/%s.json" % [dir, base]
	var n: int = 2
	while FileAccess.file_exists(path):
		path = "%s/%s_%02d.json" % [dir, base, n]
		n += 1
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(data, "  "))
	file.close()
	return path if load_active(dir) else ""


## Les fichiers de listes, du plus ancien au plus récent (l'ordre des noms suit celui des semaines).
func _week_files(dir: String) -> PackedStringArray:
	var files := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return files
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			files.append(f)
	files.sort()
	return files


func _collect_revision(dir: String, files: PackedStringArray) -> void:
	var known: Dictionary = {}
	for w: Dictionary in words:
		known[w["id"]] = true
	# Les listes les plus récentes d'abord, sans doublon, plafonnées.
	for index in range(files.size() - 2, -1, -1):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string("%s/%s" % [dir, files[index]])) != OK or not json.data is Dictionary:
			continue
		for w: Variant in (json.data as Dictionary).get("words", []):
			if revision_words.size() >= REVISION_MAX:
				return
			if w is Dictionary and w.has("id") and not known.has(w["id"]):
				known[w["id"]] = true
				revision_words.append(w)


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
