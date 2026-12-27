class_name SaveStore
extends RefCounted
## Lecture/écriture des fichiers de sauvegarde (docs/05 « Progression », « Historique des tournées »).
## Logique pure : le dossier est un paramètre. Seul GameState l'appelle, avec `user://save`.

const PROGRESS_FILE: String = "progress.json"
const PROFILE_FILE: String = "profile.json"
const HISTORY_FILE: String = "history.jsonl"
const ROUND_RESUME_FILE: String = "round_resume.json"


## Écrit `data` en JSON dans `dir/name`, via un fichier temporaire pour ne jamais laisser un fichier à moitié écrit.
static func write_json(dir: String, file_name: String, data: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var path: String = dir.path_join(file_name)
	var tmp: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return DirAccess.rename_absolute(tmp, path) == OK


## Lit `dir/name` ; un fichier absent ou illisible donne `{}` (nouvelle partie).
static func read_json(dir: String, file_name: String) -> Dictionary:
	var path: String = dir.path_join(file_name)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = _parse(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Analyse silencieuse : `JSON.parse_string` logue une erreur moteur sur un JSON invalide (et GUT la compte comme un échec).
static func _parse(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


## Ajoute une tournée (une ligne JSON) à l'historique.
static func append_round(dir: String, entry: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var path: String = dir.path_join(HISTORY_FILE)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return false
	file.seek_end()
	file.store_line(JSON.stringify(entry))
	file.close()
	return true


## Toutes les tournées, de la plus ancienne à la plus récente ; les lignes illisibles sont ignorées.
static func read_history(dir: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var path: String = dir.path_join(HISTORY_FILE)
	if not FileAccess.file_exists(path):
		return out
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		var parsed: Variant = _parse(line)
		if parsed is Dictionary:
			out.append(parsed)
	return out


## L'entrée d'historique d'une tournée finie : date, mots, résultats (docs/05).
static func round_entry(plan: SessionPlan, week: String, results: Array, duration_s: float, free_time_s: float) -> Dictionary:
	var words: Array[String] = []
	var result_dicts: Array[Dictionary] = []
	for result: ExerciseResult in results:
		result_dicts.append(result.to_dict())
		if result.item_id != "" and not words.has(result.item_id):
			words.append(result.item_id)
	return {
		"date": plan.date,
		"week": week,
		"role": plan.role,
		"seed": plan.seed,
		"words": words,
		"plan": plan.to_dict(),
		"results": result_dicts,
		"duration_s": duration_s,
		"free_time_s": free_time_s,
	}
