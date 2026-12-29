extends Node
## Autoload Speech : lit un texte à voix haute (docs/04, docs/07).
## 1. voix générée en cache (user://voice/<sha1>.mp3), 2. sinon synthèse vocale du système.
## Ne contacte jamais ElevenLabs : la génération se fait sur la machine du parent
## (tools/voices/generate_week.py). La clé de cache est la même que celle de ce script.

const VOICE_CONFIG: String = "res://data/voice.json"
const CACHE_DIR: String = "user://voice"

var config: Dictionary = {}
var cache_dir: String = CACHE_DIR
## Dernier mode utilisé : "cache", "tts" ou "none" (suivi parent : mot joué en secours).
var last_mode: String = "none"

var _player: AudioStreamPlayer
## Clips (chemins) qui restent à jouer après celui en cours.
var _queue: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_player.finished.connect(_play_next)
	config = load_config(VOICE_CONFIG)


func load_config(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


static func normalize(text: String) -> String:
	var t: String = text.to_lower().replace("\t", " ").replace("\n", " ")
	return " ".join(t.split(" ", false))


func cache_key(text: String) -> String:
	var settings: String = "stability=%.2f;similarity=%.2f" % [float(config.get("stability", 0.0)), float(config.get("similarity", 0.0))]
	var payload: String = "\n".join([normalize(text), str(config.get("voice_id", "")), str(config.get("model", "")), str(config.get("language", "")), settings])
	return payload.sha1_text()


func cache_path(text: String) -> String:
	return "%s/%s.mp3" % [cache_dir, cache_key(text)]


func has_cached(text: String) -> bool:
	return FileAccess.file_exists(cache_path(text))


## Découpe un texte lu en clips : une phrase (ou un « … : ») par clip, point final retiré.
## Identique à `split_clips` de tools/voices/voice_cache.py (tests/fixtures/voice_clips.json).
static func split_clips(text: String) -> PackedStringArray:
	var flat: String = " ".join(text.replace("\t", " ").replace("\n", " ").split(" ", false))
	var out := PackedStringArray()
	var start: int = 0
	for i: int in flat.length():
		var next_is_space: bool = i + 1 < flat.length() and flat[i + 1] == " "
		if next_is_space and flat[i] in [".", "!", "?", "\u2026", ":"]:
			_add_clip(out, flat.substr(start, i + 1 - start))
			start = i + 2
	_add_clip(out, flat.substr(start))
	return out


static func _add_clip(out: PackedStringArray, raw: String) -> void:
	var clip: String = raw.strip_edges()
	if clip.ends_with("."):
		clip = clip.left(-1).strip_edges()
	if not clip.is_empty():
		out.append(clip)


## Les fichiers à jouer pour `text`, dans l'ordre : le texte entier s'il est en cache, sinon un
## fichier par clip. Vide si un seul manque (alors tout le texte part en secours : pas de demi-voix).
func clip_paths(text: String) -> Array[String]:
	var paths: Array[String] = []
	if has_cached(text):
		paths.append(cache_path(text))
		return paths
	for clip: String in split_clips(text):
		if not has_cached(clip):
			return []
		paths.append(cache_path(clip))
	return paths


## Lit `text`. Renvoie le mode utilisé ("cache", "tts" ou "none").
func speak(text: String) -> String:
	_queue.clear()
	var paths: Array[String] = clip_paths(text)
	if not paths.is_empty():
		DisplayServer.tts_stop()
		_queue = paths
		if _play_next():
			last_mode = "cache"
			return last_mode
	var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("fr")
	if voices.is_empty():
		last_mode = "none"
		return last_mode
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, voices[0])
	last_mode = "tts"
	return last_mode


## Joue le clip suivant de la file. Renvoie faux si rien n'a pu être joué.
func _play_next() -> bool:
	while not _queue.is_empty():
		var path: String = _queue.pop_front()
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var stream: AudioStreamMP3 = AudioStreamMP3.new()
		stream.data = f.get_buffer(f.get_length())
		_player.stream = stream
		_player.play()
		return true
	return false


## Vrai tant qu'une lecture est en cours (voix en cache ou synthèse du système).
func is_speaking() -> bool:
	if _player != null and (_player.playing or not _queue.is_empty()):
		return true
	return last_mode == "tts" and DisplayServer.tts_is_speaking()


## Lit un mot de la liste hebdo (entrée de `words` : voir docs/05).
func speak_word(word: Dictionary) -> String:
	return speak(str(word.get("display", word.get("text", ""))))
