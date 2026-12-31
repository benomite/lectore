extends Node
## Autoload Speech : lit un texte à voix haute (docs/04, docs/07).
## 1. voix générée en cache (user://voice/<sha1>.mp3), 2. sinon synthèse vocale du système.
## Ne contacte jamais ElevenLabs : la génération se fait sur la machine du parent
## (tools/voices/generate_week.py). La clé de cache est la même que celle de ce script.

const VOICE_CONFIG: String = "res://data/voice.json"
const CACHE_DIR: String = "user://voice"

signal voiced(who: String)

const READER: String = ""
const HEARD_EVERYWHERE: float = 100000.0
const NEVER_FAINTER: float = 0.01
const PANNING: float = 0.8

var config: Dictionary = {}
var villager: String = READER
var cache_dir: String = CACHE_DIR
## Dernier mode utilisé : "cache", "tts" ou "none" (suivi parent : mot joué en secours).
var last_mode: String = "none"

var _player: AudioStreamPlayer2D
## Clips (chemins) qui restent à jouer après celui en cours.
var _queue: Array[String] = []
var _speakers: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer2D.new()
	_player.max_distance = HEARD_EVERYWHERE
	_player.attenuation = NEVER_FAINTER
	_player.panning_strength = PANNING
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


func voice_id_of(who: String) -> String:
	return str((config.get("villager_voices", {}) as Dictionary).get(who, config.get("voice_id", "")))


func cache_key(text: String, who: String = READER) -> String:
	var settings: String = "stability=%.2f;similarity=%.2f" % [float(config.get("stability", 0.0)), float(config.get("similarity", 0.0))]
	var payload: String = "\n".join([normalize(text), voice_id_of(who), str(config.get("model", "")), str(config.get("language", "")), settings])
	return payload.sha1_text()


func cache_path(text: String, who: String = READER) -> String:
	return "%s/%s.mp3" % [cache_dir, cache_key(text, who)]


func has_cached(text: String, who: String = READER) -> bool:
	return FileAccess.file_exists(cache_path(text, who))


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


## Les fichiers à jouer pour `text`, dans l'ordre, chacun par qui le dit. Vide si un seul manque (alors
## tout le texte part en secours : pas de demi-voix).
func clip_paths(text: String) -> Array[String]:
	var paths: Array[String] = []
	for clip: String in _clips_of(text):
		var who: String = who_says(clip)
		if not has_cached(clip, who):
			return []
		paths.append(cache_path(clip, who))
	return paths


func _clips_of(text: String) -> PackedStringArray:
	return PackedStringArray([text]) if has_cached(text, who_says(text)) else split_clips(text)


## Qui dit cette phrase : l'habitant devant l'enfant si elle est à lui, l'oiseau bleu sinon.
func who_says(clip: String) -> String:
	return villager if villager != READER and has_cached(clip, villager) else READER


## Lit `text`. Renvoie le mode utilisé ("cache", "tts" ou "none").
func speak(text: String) -> String:
	_queue.clear()
	heard_from(get_viewport().get_visible_rect().size * 0.5)
	_speakers.clear()
	var paths: Array[String] = clip_paths(text)
	if not paths.is_empty():
		DisplayServer.tts_stop()
		_queue = paths
		for clip: String in _clips_of(text):
			_speakers.append(who_says(clip))
		if _play_next():
			last_mode = "cache"
			return last_mode
	var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("fr")
	if voices.is_empty():
		last_mode = "none"
		return last_mode
	DisplayServer.tts_stop()
	voiced.emit(READER)
	DisplayServer.tts_speak(text, voices[0])
	last_mode = "tts"
	return last_mode


func play_recording(recording: AudioStream, who: String) -> void:
	_queue.clear()
	_speakers.clear()
	DisplayServer.tts_stop()
	heard_from(get_viewport().get_visible_rect().size * 0.5)
	villager = who
	last_mode = "cache"
	_player.stream = recording
	voiced.emit(who)
	_player.play()


func heard_from(spot_on_screen: Vector2) -> void:
	_player.global_position = spot_on_screen


## Joue le clip suivant de la file. Renvoie faux si rien n'a pu être joué.
func _play_next() -> bool:
	while not _queue.is_empty():
		var path: String = _queue.pop_front()
		var who: String = _speakers.pop_front()
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var stream: AudioStreamMP3 = AudioStreamMP3.new()
		stream.data = f.get_buffer(f.get_length())
		_player.stream = stream
		voiced.emit(who)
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
