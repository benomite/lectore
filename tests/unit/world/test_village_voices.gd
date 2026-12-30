extends GutTest

const LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")

var speech: Node
var home: String
var kept_dir: String
var voices: VillageVoices
var baker: Node3D


func before_each() -> void:
	speech = get_node(^"/root/Speech")
	kept_dir = speech.cache_dir
	home = ProjectSettings.globalize_path("res://.godot/test_saves/village_voices")
	DirAccess.make_dir_recursive_absolute(home)
	speech.cache_dir = home
	voices = VillageVoices.new()
	voices.bird = GuideBird.new()
	add_child_autofree(voices.bird)
	voices.bubble = LABEL.instantiate() as WordLabel
	add_child_autofree(voices.bubble)
	baker = Node3D.new()
	add_child_autofree(baker)
	add_child_autofree(voices)


func after_each() -> void:
	speech.cache_dir = kept_dir
	speech.villager = ""
	for file: String in DirAccess.get_files_at(home):
		DirAccess.remove_absolute(home.path_join(file))


func _record(text: String, who: String) -> void:
	FileAccess.open(speech.cache_path(text, who), FileAccess.WRITE).store_buffer(PackedByteArray([0]))


func test_a_villager_says_his_own_lines_and_the_bird_reads_the_rest() -> void:
	_record("Bonjour facteur", "mme_farine")
	_record("chapeau", "")
	voices.belong_to("mme_farine", baker)
	assert_eq(speech.who_says("Bonjour facteur"), "mme_farine")
	assert_eq(speech.who_says("chapeau"), "")
	voices.fall_silent()
	assert_eq(speech.who_says("Bonjour facteur"), "", "partie, elle ne parle plus")


func test_the_bird_reads_the_rest_of_a_text_that_a_villager_begins() -> void:
	_record("Lis la phrase", "mme_farine")
	_record("Nous sommes des fleurs", "")
	voices.belong_to("mme_farine", baker)
	assert_eq(speech.clip_paths("Lis la phrase. Nous sommes des fleurs."), [
		speech.cache_path("Lis la phrase", "mme_farine"), speech.cache_path("Nous sommes des fleurs"),
	] as Array[String])


func test_each_villager_has_clips_of_his_own() -> void:
	assert_ne(speech.cache_path("Bonjour", "mme_farine"), speech.cache_path("Bonjour", "papi_gaston"))
	assert_ne(speech.cache_path("Bonjour", "mme_farine"), speech.cache_path("Bonjour"))


func test_the_voice_comes_from_the_body_that_speaks() -> void:
	voices.belong_to("mme_farine", baker)
	speech.voiced.emit("mme_farine")
	assert_eq(voices._saying, baker)
	speech.voiced.emit("")
	assert_eq(voices._saying, voices.bird)
