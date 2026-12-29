extends GutTest
## #142 : le parent enregistre la semaine, les voix manquantes sont demandées (réseau simulé),
## une seule fois chacune, dans le cache que Speech lit ; sans clé ou en cas d'échec, rien ne bloque.

const SPEECH := preload("res://scripts/core/speech.gd")

var speech: Node
var generator: VoiceGenerator
var calls: Array[String] = []
var fail_on: String = ""
var root_dir: String = ""


func before_each() -> void:
	calls.clear()
	fail_on = ""
	speech = SPEECH.new()
	# Sous .godot/ (ignoré par git) : inscriptible même dans le bac à sable d'un agent.
	root_dir = ProjectSettings.globalize_path("res://.godot/test_saves/voices_%d" % Time.get_ticks_usec())
	speech.cache_dir = root_dir.path_join("voice")
	add_child_autofree(speech)
	speech.config = {"voice_id": "voiceX", "model": "eleven_v4", "language": "fr", "stability": 0.5, "similarity": 0.75}
	_clear(speech.cache_dir)
	generator = VoiceGenerator.new()
	generator.speech = speech
	generator.key = "sk_test"
	generator.fetcher = _fake_fetch
	add_child_autofree(generator)


func after_each() -> void:
	_clear(speech.cache_dir)
	DirAccess.remove_absolute(speech.cache_dir)
	_clear(root_dir.path_join("key_home/.config/lectore"))
	DirAccess.remove_absolute(root_dir.path_join("key_home/.config/lectore"))


func _fake_fetch(text: String, _api_key: String) -> Dictionary:
	calls.append(text)
	if text == fail_on:
		return {"ok": false, "error": "ElevenLabs a répondu HTTP 401"}
	return {"ok": true, "bytes": PackedByteArray([1, 2, 3])}


func _clear(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))


func test_missing_clips_are_written_where_speech_reads_them() -> void:
	var report: Dictionary = await generator.generate(PackedStringArray(["chapeau", "le chapeau"]))
	assert_eq(calls, ["chapeau", "le chapeau"])
	assert_eq(report["written"], 2)
	assert_true(speech.has_cached("chapeau"))
	assert_true(FileAccess.file_exists("%s/%s.mp3" % [speech.cache_dir, speech.cache_key("le chapeau")]))
	assert_eq(report["failed"], 0)


func test_clips_already_in_the_cache_are_not_requested_again() -> void:
	await generator.generate(PackedStringArray(["chapeau", "cheval"]))
	calls.clear()
	var report: Dictionary = await generator.generate(PackedStringArray(["chapeau", "cheval", "bateau"]))
	assert_eq(calls, ["bateau"])
	assert_eq(report["cached"], 2)
	var again: Dictionary = await generator.generate(PackedStringArray(["chapeau", "cheval", "bateau"]))
	assert_eq(calls, ["bateau"], "rien de plus demandé")
	assert_eq(again["requested"], 0)


func test_a_failure_stops_the_run_and_says_so_in_plain_text_without_the_key() -> void:
	fail_on = "cheval"
	var report: Dictionary = await generator.generate(PackedStringArray(["chapeau", "cheval", "bateau"]))
	assert_eq(calls, ["chapeau", "cheval"])
	assert_true(speech.has_cached("chapeau"))
	assert_false(speech.has_cached("cheval"))
	assert_eq(report["failed"], 2)
	assert_string_contains(report["message"], "voix du système")
	assert_false("sk_test" in str(report["message"]))


func test_without_a_key_nothing_is_requested_and_the_message_names_the_system_voice() -> void:
	if OS.get_environment(VoiceGenerator.KEY_ENV) != "":
		pending("ELEVENLABS_API_KEY défini sur cette machine")
		return
	generator.key = ""
	generator.fetcher = Callable()
	generator.key_home = root_dir.path_join("no_key_home")
	var report: Dictionary = await generator.generate(PackedStringArray(["chapeau"]))
	assert_eq(report["written"], 0)
	assert_eq(report["failed"], 1)
	assert_string_contains(report["message"], "voix du système")
	assert_eq(calls, [])
	assert_false(speech.has_cached("chapeau"))


func test_the_key_is_read_from_a_file_outside_the_repository() -> void:
	if OS.get_environment(VoiceGenerator.KEY_ENV) != "":
		pending("ELEVENLABS_API_KEY défini sur cette machine")
		return
	var home: String = root_dir.path_join("key_home")
	DirAccess.make_dir_recursive_absolute(home.path_join(".config/lectore"))
	var f: FileAccess = FileAccess.open(home.path_join(VoiceGenerator.KEY_FILE), FileAccess.WRITE)
	f.store_string("sk_from_file\n")
	f.close()
	assert_eq(VoiceGenerator.read_key(home), "sk_from_file")
	DirAccess.remove_absolute(home.path_join(VoiceGenerator.KEY_FILE))
	assert_eq(VoiceGenerator.read_key(home), "")


func test_a_lone_letter_is_said_by_its_name_and_a_word_as_it_is_written() -> void:
	var cfg: Dictionary = {"spoken_as": {"t": "té"}}
	assert_eq(generator.spoken_form("T", cfg), "té")
	assert_eq(generator.spoken_form("tarte", cfg), "tarte")


func test_a_blank_is_a_pause_and_never_read_as_underscores() -> void:
	assert_eq(generator.spoken_form("Le facteur livre une ___", {}), "Le facteur livre une …")
