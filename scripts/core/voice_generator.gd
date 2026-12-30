class_name VoiceGenerator
extends Node
## Génère les voix ElevenLabs manquantes d'une semaine, depuis l'espace parent (docs/07, ADR 0003).
## Jamais pendant une tournée : seulement quand le parent enregistre la semaine, une fois par clip
## manquant (le cache est `user://voice/`, même clé que `Speech.cache_key`). Un échec laisse la voix
## du système en secours et ne bloque jamais l'enregistrement. Les messages sont du texte simple.
## Même source de clé que tools/voices/voice_cache.py : variable d'environnement, sinon fichier
## sur la machine du parent, jamais dans le dépôt ni dans le build.

signal progress(message: String)

const KEY_ENV: String = "ELEVENLABS_API_KEY"
const KEY_FILE: String = ".config/lectore/elevenlabs.key"
const URL: String = "https://api.elevenlabs.io/v1/text-to-speech/%s?output_format=mp3_44100_128"
const TIMEOUT_SECONDS: float = 60.0
const READY: String = "Les voix sont prêtes (%d nouveaux clips)."

## Le moteur de voix (clé de cache, dossier du cache) : l'autoload Speech, ou celui d'un test.
var speech: Node = null
## La clé ElevenLabs ; vide : `read_key()` la cherche.
var key: String = ""
## Le dossier personnel où chercher le fichier de clé ; vide : celui de l'utilisateur (les tests en imposent un).
var key_home: String = ""
## Appel réseau : `func(text: String, api_key: String) -> Dictionary` { ok: bool, bytes: PackedByteArray, error: String }.
## Les tests le remplacent ; par défaut, une requête ElevenLabs.
var fetcher: Callable = Callable()


## La clé sur la machine du parent : variable d'environnement, sinon `~/.config/lectore/elevenlabs.key`.
static func read_key(home: String = "") -> String:
	var env: String = OS.get_environment(KEY_ENV).strip_edges()
	if env != "":
		return env
	if home == "":
		home = OS.get_environment("HOME") if OS.get_environment("HOME") != "" else OS.get_environment("USERPROFILE")
	if home == "":
		return ""
	var path: String = home.path_join(KEY_FILE)
	return FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""


## Prépare la voix de lecture puis celle de chaque habitant ; s'arrête au premier échec.
func generate_round(week: Dictionary, rule_dirs: PackedStringArray) -> Dictionary:
	var report: Dictionary = await generate(RoundTexts.reader_texts(week, rule_dirs))
	var by_villager: Dictionary = RoundTexts.villager_texts(week, rule_dirs)
	for who: String in by_villager:
		if int(report["failed"]) > 0:
			return report
		var one: Dictionary = await generate(by_villager[who], who)
		for count: String in ["requested", "cached", "written", "failed"]:
			report[count] = int(report[count]) + int(one[count])
		if int(one["requested"]) > 0:
			report["message"] = one["message"] if int(one["failed"]) > 0 else READY % int(report["written"])
	return report


## Les textes de `texts` qui ne sont pas encore dans le cache, dits par `who`.
func missing(texts: PackedStringArray, who: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	for text: String in texts:
		if not _speech().call(&"has_cached", text, who):
			out.append(text)
	return out


## Génère ce qui manque pour `texts`, un clip après l'autre. Renvoie un compte rendu :
## { requested, cached, written, failed, message } ; `message` est du texte simple pour le parent.
func generate(texts: PackedStringArray, who: String = "") -> Dictionary:
	var todo: PackedStringArray = missing(texts, who)
	var report: Dictionary = {"requested": todo.size(), "cached": texts.size() - todo.size(), "written": 0, "failed": 0, "message": ""}
	if todo.is_empty():
		report["message"] = "Toutes les voix sont déjà prêtes."
		return report
	var api_key: String = key if key != "" else read_key(key_home)
	var cfg: Dictionary = (_speech().get(&"config") as Dictionary).duplicate()
	cfg["voice_id"] = _speech().call(&"voice_id_of", who)
	if api_key == "" and not fetcher.is_valid():
		report["failed"] = todo.size()
		report["message"] = "Pas de clé ElevenLabs sur cet ordinateur : le jeu lira avec la voix du système."
		return report
	if str(cfg.get("voice_id", "")) == "":
		report["failed"] = todo.size()
		report["message"] = "Aucune voix choisie : le jeu lira avec la voix du système."
		return report
	DirAccess.make_dir_recursive_absolute(str(_speech().get(&"cache_dir")))
	for index: int in todo.size():
		progress.emit("Voix : %d sur %d…" % [index + 1, todo.size()])
		var result: Dictionary = await _fetch(todo[index], cfg, api_key)
		if not bool(result.get("ok", false)) or not _write(todo[index], who, result.get("bytes", PackedByteArray())):
			report["failed"] = todo.size() - index
			report["message"] = "Les voix n'ont pas toutes pu être préparées (%s) : %d clips lus avec la voix du système, le reste est prêt." % [str(result.get("error", "écriture impossible")), todo.size() - index]
			return report
		report["written"] = int(report["written"]) + 1
	report["message"] = READY % todo.size()
	return report


func _write(text: String, who: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return false
	var f: FileAccess = FileAccess.open(str(_speech().call(&"cache_path", text, who)), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return true


func spoken_form(text: String, cfg: Dictionary) -> String:
	return str((cfg.get("spoken_as", {}) as Dictionary).get(_speech().call(&"normalize", text), text)).replace("___", "…")


func _fetch(text: String, cfg: Dictionary, api_key: String) -> Dictionary:
	if fetcher.is_valid():
		return await fetcher.call(text, api_key)
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SECONDS
	add_child(http)
	var body: String = JSON.stringify({
		"text": spoken_form(text, cfg),
		"model_id": str(cfg.get("model", "")),
		"language_code": str(cfg.get("language", "")),
		"voice_settings": {"stability": float(cfg.get("stability", 0.0)), "similarity_boost": float(cfg.get("similarity", 0.0))},
	})
	var headers: PackedStringArray = ["xi-api-key: " + api_key, "Content-Type: application/json", "Accept: audio/mpeg"]
	var started: Error = http.request(URL % str(cfg.get("voice_id", "")), headers, HTTPClient.METHOD_POST, body)
	if started != OK:
		http.queue_free()
		return {"ok": false, "error": "pas de réseau"}
	var answer: Array = await http.request_completed
	http.queue_free()
	# Jamais d'en-têtes ni de requête dans le message : la clé y est.
	if int(answer[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "pas de réseau"}
	if int(answer[1]) != 200:
		return {"ok": false, "error": "ElevenLabs a répondu HTTP %d" % int(answer[1])}
	return {"ok": true, "bytes": answer[3]}


func _speech() -> Node:
	if speech == null:
		speech = get_node_or_null(^"/root/Speech")
	return speech
