extends GutTest
## #307 : une histoire de village racontée par lettres sur une semaine de tournées. Elle se lit au retour,
## prend les mots de la semaine, finit avec la grande livraison, et ne met sous les yeux de l'enfant
## aucun mot au-delà de son niveau sans ses syllabes.

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const MAX_SENTENCES: int = 4
const MIN_SENTENCES: int = 2
const MAX_WORDS_PER_SENTENCE: int = 14

var data: Dictionary
var words: Array
var director: Node
var state: Node
var save_dir: String = ""


func before_each() -> void:
	data = StoryLetter.load_data()
	var bank: Node = autofree(WORD_BANK.new())
	assert_true(bank.load_file(WEEK_PATH))
	words = bank.words
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/story_%d" % Time.get_ticks_usec())
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _play_round(seed: int) -> Dictionary:
	director.start_round(seed, "2026-12-21")
	while director.current_step()["kind"] != "return":
		var step: Dictionary = director.current_step()
		var results: Array[ExerciseResult] = []
		for id: String in (step["request"] as ExerciseRequest).item_ids():
			var result := ExerciseResult.new()
			result.item_id = id
			result.success = true
			result.attempts = 1
			results.append(result)
		director.complete_step(results)
	return director.finish_round()


func _sentences(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for part: String in text.replace("!", ".").replace("?", ".").split(".", false):
		if part.strip_edges() != "":
			out.append(part.strip_edges())
	return out


func test_the_week_tells_one_story_over_its_rounds_and_ends_with_the_big_delivery() -> void:
	var texts: Array[String] = []
	for round_number: int in [1, 2, 3]:
		var summary: Dictionary = _play_round(round_number)
		assert_false((summary["story"] as Dictionary).is_empty(), "le tour %d apporte une lettre" % round_number)
		assert_eq(summary["story"]["chapter"], round_number)
		texts.append(summary["story"]["text"])
		if round_number == 3:
			assert_true(summary["big_delivery_success"], "la grande livraison est le tour 3")
			assert_eq(summary["story"]["chapter"], summary["story"]["chapters"], "la dernière lettre finit l'histoire")
	var authors: Dictionary = {}
	for round_number: int in [1, 2, 3]:
		authors[StoryLetter.letter_for(director.week, round_number - 1, words)["author"]] = true
	assert_eq(authors.size(), 1, "un seul habitant raconte la semaine")
	assert_ne(texts[0], texts[1])
	assert_ne(texts[1], texts[2])


func test_the_round_after_the_big_delivery_brings_no_letter() -> void:
	for round_number: int in [1, 2, 3]:
		_play_round(round_number)
	assert_true((_play_round(4)["story"] as Dictionary).is_empty())


func test_a_letter_is_built_from_the_weeks_words() -> void:
	for chapter: int in 3:
		var letter: Dictionary = StoryLetter.letter_for("2026-W52", chapter, words)
		var used: int = 0
		for word: Dictionary in words:
			if str(letter["text"]).contains(str(word["text"])):
				used += 1
		assert_gte(used, 2, "le chapitre %d dit au moins deux mots de la semaine" % (chapter + 1))


func test_letters_are_two_to_four_short_sentences() -> void:
	for story: Dictionary in data["stories"]:
		for chapter: String in story["chapters"]:
			var sentences: PackedStringArray = _sentences(StoryLetter.fill(chapter, words, 0))
			assert_gte(sentences.size(), MIN_SENTENCES, chapter)
			assert_lte(sentences.size(), MAX_SENTENCES, chapter)
			for sentence: String in sentences:
				assert_lte(sentence.split(" ", false).size(), MAX_WORDS_PER_SENTENCE, "phrase courte : " + sentence)


func test_every_story_has_a_letter_per_round_up_to_the_big_delivery() -> void:
	var week_rounds_before_big_delivery: int = SessionPlanner.ROLES.find("succeed") + 1
	for story: Dictionary in data["stories"]:
		assert_eq((story["chapters"] as Array).size(), week_rounds_before_big_delivery, story["id"])
		assert_ne(StoryLetter.author_name(str(story["author"])), "", "l'auteur est un habitant du village")


func test_no_word_is_beyond_the_childs_level_without_its_syllables() -> void:
	for story: Dictionary in data["stories"]:
		for chapter: String in story["chapters"]:
			for first: int in words.size():
				var text: String = StoryLetter.fill(chapter, words, first)
				assert_eq(StoryLetter.unexplained_words(text, words, data), PackedStringArray(), "mots sans syllabes dans : " + text)


func test_an_unknown_word_is_found_when_it_has_no_syllables() -> void:
	var found: PackedStringArray = StoryLetter.unexplained_words("Cher facteur, un extraordinaire cadeau.", [], data)
	assert_eq(found, PackedStringArray(["extraordinaire", "cadeau"]))


func test_hard_words_of_a_letter_come_with_their_syllables() -> void:
	var letter: Dictionary = StoryLetter.letter_for("2026-W52", 0, words, {
		"stories": [{"author": "mme_farine", "chapters": ["Une fête au village avec {word} et {next}."]}],
		"hard_words": data["hard_words"],
	})
	var helped: Dictionary = {}
	for entry: Dictionary in letter["helped"]:
		helped[entry["text"]] = entry["syllables"]
	assert_eq(helped["fête"], ["fê", "te"])
	assert_eq(helped["village"], ["vil", "la", "ge"])
	assert_true(helped.has(str(words[0]["text"])), "les mots de la semaine aussi")
	assert_eq(helped[str(words[0]["text"])], words[0]["syllables"])


func test_every_letter_can_be_read_aloud_from_the_voice_list() -> void:
	var week: Dictionary = {"words": words}
	var clips: PackedStringArray = RoundTexts.round_texts(week)
	for story: Dictionary in data["stories"]:
		for chapter: String in story["chapters"]:
			for first: int in words.size():
				for clip: String in Speech.split_clips(StoryLetter.fill(chapter, words, first)):
					assert_true(clips.has(clip), "pas de voix pour : " + clip)
	for hard: String in data["hard_words"]:
		assert_true(clips.has(hard), "pas de voix pour le mot " + hard)
