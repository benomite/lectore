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


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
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
	var payload: String = "\n".join([normalize(text), str(config.get("voice_id", "")), str(config.get("model", "")), settings])
	return payload.sha1_text()


func cache_path(text: String) -> String:
	return "%s/%s.mp3" % [cache_dir, cache_key(text)]


func has_cached(text: String) -> bool:
	return FileAccess.file_exists(cache_path(text))


## Lit `text`. Renvoie le mode utilisé ("cache", "tts" ou "none").
func speak(text: String) -> String:
	if has_cached(text):
		var f: FileAccess = FileAccess.open(cache_path(text), FileAccess.READ)
		if f != null:
			var stream: AudioStreamMP3 = AudioStreamMP3.new()
			stream.data = f.get_buffer(f.get_length())
			_player.stream = stream
			_player.play()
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


## Vrai tant qu'une lecture est en cours (voix en cache ou synthèse du système).
func is_speaking() -> bool:
	if _player != null and _player.playing:
		return true
	return last_mode == "tts" and DisplayServer.tts_is_speaking()


## Lit un mot de la liste hebdo (entrée de `words` : voir docs/05).
func speak_word(word: Dictionary) -> String:
	return speak(str(word.get("display", word.get("text", ""))))
