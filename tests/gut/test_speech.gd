extends GutTest
## Speech : clé de cache identique à tools/voices/voice_cache.py, repli sur la synthèse système.

var speech: Node


func before_each() -> void:
	speech = load("res://scripts/core/speech.gd").new()
	speech.cache_dir = "user://voice_test"
	add_child_autofree(speech)
	# Après _ready, qui charge data/voice.json : la voix des tests est fixe.
	speech.config = {"voice_id": "voiceX", "model": "eleven_multilingual_v2", "stability": 0.5, "similarity": 0.75}
	DirAccess.make_dir_recursive_absolute(speech.cache_dir)


func test_cache_key_matches_python_tool() -> void:
	var payload: String = "chapeau\nvoiceX\neleven_multilingual_v2\nstability=0.50;similarity=0.75"
	assert_eq(speech.cache_key("  Chapeau "), payload.sha1_text())


func test_cached_word_is_played_from_cache() -> void:
	var f: FileAccess = FileAccess.open(speech.cache_path("chapeau"), FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0]))
	f.close()
	assert_true(speech.has_cached("chapeau"))
	DirAccess.remove_absolute(speech.cache_path("chapeau"))


func test_without_cache_game_still_speaks_with_system_tts() -> void:
	var mode: String = speech.speak("jamais généré")
	assert_true(mode == "tts" or mode == "none", "repli système (none si l'OS n'a aucune voix fr)")
	assert_ne(mode, "cache")


func test_split_clips_matches_the_python_tool_on_the_shared_fixture() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/voice_clips.json"))
	assert_gt(cases.size(), 0)
	for c: Dictionary in cases:
		assert_eq(Array(speech.split_clips(str(c["text"]))), c["clips"], str(c["text"]))


func test_a_sentence_text_is_played_from_its_cached_clips_not_the_robotic_voice() -> void:
	speech.cache_dir = ProjectSettings.globalize_path("res://.godot/test_saves/voice_clips")
	DirAccess.make_dir_recursive_absolute(speech.cache_dir)
	var text: String = "Compte les colis. Choisis la bonne étiquette."
	for clip: String in speech.split_clips(text):
		var f: FileAccess = FileAccess.open(speech.cache_path(clip), FileAccess.WRITE)
		f.store_buffer(_mp3_frame())
		f.close()
	assert_eq(speech.clip_paths(text).size(), 2)
	assert_eq(speech.speak(text), "cache")
	for clip: String in speech.split_clips(text):
		DirAccess.remove_absolute(speech.cache_path(clip))


func test_one_missing_clip_sends_the_whole_text_to_the_fallback_not_half_a_voice() -> void:
	speech.cache_dir = ProjectSettings.globalize_path("res://.godot/test_saves/voice_clips")
	DirAccess.make_dir_recursive_absolute(speech.cache_dir)
	var f: FileAccess = FileAccess.open(speech.cache_path("Compte les colis"), FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0]))
	f.close()
	assert_eq(speech.clip_paths("Compte les colis. Phrase jamais générée."), [] as Array[String])
	assert_ne(speech.speak("Compte les colis. Phrase jamais générée."), "cache")
	DirAccess.remove_absolute(speech.cache_path("Compte les colis"))


## Une image MP3 silencieuse (MPEG-1 couche III, 128 kbit/s, 44,1 kHz, 417 octets) : Godot la décode.
func _mp3_frame() -> PackedByteArray:
	var frame := PackedByteArray([0xFF, 0xFB, 0x90, 0x00])
	frame.resize(417)
	return frame
