extends GutTest
## Speech : clé de cache identique à tools/voices/voice_cache.py, repli sur la synthèse système.

var speech: Node


func before_each() -> void:
	speech = load("res://scripts/core/speech.gd").new()
	speech.config = {"voice_id": "voiceX", "model": "eleven_multilingual_v2", "stability": 0.5, "similarity": 0.75}
	speech.cache_dir = "user://voice_test"
	add_child_autofree(speech)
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
